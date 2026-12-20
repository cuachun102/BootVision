#import "BVSourceSpringBoard.h"
#import "BVStrings.h"
#import <UIKit/UIKit.h>
#import <notify.h>

@implementation BVSourceSpringBoard {
    NSMutableArray *_tokens;
    NSMutableArray *_observers;
    BVLogEmitter _emit;
}
- (NSString *)name { return @"springboard"; }

- (void)ev:(NSString *)msg level:(BVLogLevel)lvl {
    BVLogEmitter e = _emit;
    if (e) e([BVLogEvent eventWithGroup:BVLogGroupSpringBoard level:lvl process:@"SpringBoard" pid:getpid() date:[NSDate date] message:msg]);
}

- (void)startWithEmitter:(BVLogEmitter)emit {
    _emit = [emit copy];
    _tokens = [NSMutableArray array]; _observers = [NSMutableArray array];
    __weak typeof(self) ws = self;
    dispatch_queue_t q = dispatch_get_main_queue();

    // Darwin notifications (names used by SpringBoard; if one never fires we simply never see it).
    struct { const char *name; NSString *key; BOOL ready; BOOL hasState; } d[] = {
        { "com.apple.springboard.finishedstartup", @"sb.event.finished",  YES, NO  },
        { "com.apple.springboard.lockstate",       @"sb.event.lockstate", YES, YES },
        { "com.apple.springboard.hasBlankedScreen",@"sb.event.blank",     NO,  YES },
    };
    for (size_t i = 0; i < sizeof(d) / sizeof(d[0]); i++) {
        NSString *key = d[i].key; BOOL ready = d[i].ready, hasState = d[i].hasState;
        int tok = 0;
        uint32_t st = notify_register_dispatch(d[i].name, &tok, q, ^(int t) {
            __strong typeof(ws) s = ws; if (!s) return;
            uint64_t state = 0; if (hasState) notify_get_state(t, &state);
            [s ev:(hasState ? BVLF(key, state) : BVL(key)) level:BVLogLevelInfo];
            if (ready && s.onReadySignal) s.onReadySignal();
        });
        if (st == NOTIFY_STATUS_OK) [_tokens addObject:@(tok)];
    }

    // Public UIKit notifications
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    NSArray *pairs = @[ @[UIApplicationDidFinishLaunchingNotification, @"sb.event.launched"],
                        @[UIApplicationDidBecomeActiveNotification, @"sb.event.active"],
                        @[UIApplicationProtectedDataDidBecomeAvailable, @"sb.event.protected"] ];
    for (NSArray *p in pairs) {
        NSString *key = p[1];
        id o = [nc addObserverForName:p[0] object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { [ws ev:BVL(key) level:BVLogLevelInfo]; }];
        [_observers addObject:o];
    }
}

- (void)stop {
    for (NSNumber *t in _tokens) notify_cancel(t.intValue);
    [_tokens removeAllObjects];
    for (id o in _observers) [NSNotificationCenter.defaultCenter removeObserver:o];
    [_observers removeAllObjects];
    _emit = nil; self.onReadySignal = nil;
}
@end
