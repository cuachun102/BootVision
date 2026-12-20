#import "BVLogCollector.h"
#import "BVLogParser.h"
#import "BVLogSource.h"
#import "BVSourceSystem.h"
#import "BVSourceProcess.h"
#import "BVSourceImages.h"
#import "BVSourceKernel.h"
#import "BVSourceSpringBoard.h"
#import "BVSourceStream.h"
#import <os/lock.h>

// Threading model
//  * emit() may be called from any thread. It only touches counters under `_lock` and decides, BEFORE allocating
//    anything, whether there is room. A full queue costs one integer increment (no parsing, no allocation).
//  * Parsing (regex, dedupe set) runs on `_parseQueue`, so BVLogParser needs no locking and the lock is never held
//    during slow work. `_inflight` counts events handed to the parse queue but not yet queued, so the cap is exact.
@implementation BVLogCollector {
    BVBootContext *_ctx; BVPreferences *_prefs;
    NSArray<id<BVLogSource>> *_sources;
    BVSourceSpringBoard *_sbSource;
    BVLogParser *_parser;
    dispatch_queue_t _parseQueue;
    NSMutableArray<BVLogEvent *> *_pending;
    os_unfair_lock _lock;
    CFAbsoluteTime _lastActivity, _startTime;
    NSUInteger _inflight;
    uint64_t _dropped, _droppedReported;
    BOOL _firstBatchDone, _stopped;
}

- (instancetype)initWithContext:(BVBootContext *)ctx prefs:(BVPreferences *)prefs {
    if ((self = [super init])) {
        _ctx = ctx; _prefs = prefs; _lock = OS_UNFAIR_LOCK_INIT;
        _pending = [NSMutableArray array];
        _parseQueue = dispatch_queue_create("com.bootvision.parse", DISPATCH_QUEUE_SERIAL);
        _parser = [[BVLogParser alloc] initWithBootTime:ctx.bootTime springBoardStart:ctx.springBoardStart enabledGroups:prefs.enabledGroups];
    }
    return self;
}

- (NSTimeInterval)secondsSinceLastActivity {
    os_unfair_lock_lock(&_lock); CFAbsoluteTime t = _lastActivity; os_unfair_lock_unlock(&_lock);
    return CFAbsoluteTimeGetCurrent() - t;
}
- (uint64_t)droppedTotal { os_unfair_lock_lock(&_lock); uint64_t d = _dropped; os_unfair_lock_unlock(&_lock); return d; }
- (uint64_t)takeNewlyDropped {
    os_unfair_lock_lock(&_lock); uint64_t d = _dropped - _droppedReported; _droppedReported = _dropped; os_unfair_lock_unlock(&_lock);
    return d;
}

- (void)ingest:(BVLogEvent *)e {
    if (!e) return;
    os_unfair_lock_lock(&_lock);
    _lastActivity = CFAbsoluteTimeGetCurrent();            // activity is independent of retention
    if (_stopped) { os_unfair_lock_unlock(&_lock); return; }
    if (_pending.count + _inflight >= BV_PENDING_CAP) { _dropped++; os_unfair_lock_unlock(&_lock); return; }
    _inflight++;
    os_unfair_lock_unlock(&_lock);

    dispatch_async(_parseQueue, ^{
        BVLogEvent *p = nil;
        @try { p = [self->_parser process:e]; } @catch (NSException *ex) { p = nil; }
        os_unfair_lock_lock(&self->_lock);
        self->_inflight--;
        if (p && !self->_stopped) [self->_pending addObject:p];
        os_unfair_lock_unlock(&self->_lock);
    });
}

- (void)start {
    _startTime = CFAbsoluteTimeGetCurrent();
    os_unfair_lock_lock(&_lock); _lastActivity = _startTime; os_unfair_lock_unlock(&_lock);

    _sbSource = [BVSourceSpringBoard new];
    __weak typeof(self) ws = self;
    _sbSource.onReadySignal = ^{ void (^cb)(void) = ws.onReadySignal; if (cb) cb(); };
    _sources = @[ [[BVSourceSystem alloc] initWithContext:_ctx prefs:_prefs], _sbSource, [BVSourceImages new],
                  [[BVSourceKernel alloc] initWithBootTime:_ctx.bootTime], [[BVSourceProcess alloc] initWithBootTime:_ctx.bootTime],
                  [[BVSourceStream alloc] initWithEnabled:_prefs.streamExperimental bootTime:_ctx.bootTime] ];
    BVLogEmitter emit = ^(BVLogEvent *e) { [ws ingest:e]; };
    for (id<BVLogSource> src in _sources) {
        @try { [src startWithEmitter:emit]; }
        @catch (NSException *ex) { BV_LOG("source %@ threw %@", src.name, ex.name); }
    }
}

- (void)stop {
    os_unfair_lock_lock(&_lock); _stopped = YES; [_pending removeAllObjects]; os_unfair_lock_unlock(&_lock);
    for (id<BVLogSource> src in _sources) { @try { [src stop]; } @catch (NSException *ex) {} }
    _sources = nil; _sbSource = nil; _onReadySignal = nil;
}

- (NSArray<BVLogEvent *> *)drainMax:(NSUInteger)max {
    // First batch waits <= 0.5 s so snapshot sources can be merged in true time order. Later batches are arrival order.
    if (!_firstBatchDone && CFAbsoluteTimeGetCurrent() - _startTime < 0.5) return @[];
    os_unfair_lock_lock(&_lock);
    NSUInteger n = _firstBatchDone ? MIN(max, _pending.count) : _pending.count;
    NSArray *out = [_pending subarrayWithRange:NSMakeRange(0, n)];
    [_pending removeObjectsInRange:NSMakeRange(0, n)];
    os_unfair_lock_unlock(&_lock);
    if (!_firstBatchDone) {
        _firstBatchDone = YES;
        // stable sort; undated events have no place in time and keep their arrival order before dated ones
        out = [out sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(BVLogEvent *a, BVLogEvent *b) {
            NSDate *da = a.date ?: NSDate.distantPast, *db = b.date ?: NSDate.distantPast;
            return [da compare:db]; }];
    }
    return out;
}
@end
