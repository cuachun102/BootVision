#import "BVController.h"
#import "BVPreferences.h"
#import "BVStrings.h"
#import "BVBootDetector.h"
#import "BVLogCollector.h"
#import "BVBootRenderer.h"
#import "BVSafetyManager.h"
#import <UIKit/UIKit.h>
#import <stdatomic.h>

static BVPreferences *gPrefs;
static BVBootContext *gCtx;
static BVLogCollector *gCollector;
static BVBootRenderer *gRenderer;
static dispatch_source_t gTimer;
static atomic_bool gReady;
static BOOL gActive, gShown;
static id gTerminateObserver;
static CFAbsoluteTime gShownAt;

@implementation BVController

+ (void)abortWithReason:(NSString *)why fatal:(BOOL)fatal {
    BV_LOG("aborting overlay: %@", why);
    [self removeTerminateObserver];
    if (gTimer) { dispatch_source_cancel(gTimer); gTimer = nil; }
    [gCollector stop]; gCollector = nil;
    [gRenderer teardownImmediately]; gRenderer = nil;
    if (fatal) [BVSafetyManager markFatal:why]; else if (gShown) [BVSafetyManager markOverlayFinished];
    gActive = NO;
}

+ (void)removeTerminateObserver {
    if (gTerminateObserver) { [NSNotificationCenter.defaultCenter removeObserver:gTerminateObserver]; gTerminateObserver = nil; }
}

+ (void)bootstrapEarly {
    @try {
        NSString *bid = NSBundle.mainBundle.bundleIdentifier;
        if (![bid isEqualToString:@"com.apple.springboard"]) return;

        gPrefs = [BVPreferences load];
        if (!gPrefs.enabled) return;

        BVSafetyDecision *d = [BVSafetyManager evaluateAtLaunchWithThreshold:gPrefs.safetyThreshold];
        if (!d.allowed) { BV_LOG("overlay skipped by fail-safe: %@", d.reason); return; }

        gCtx = [BVBootDetector evaluateAndRecord:YES];
        BOOL want = (gCtx.kind == BVBootKindFullReboot) ? gPrefs.triggerOnReboot
                  : (gCtx.kind == BVBootKindRespring)   ? gPrefs.triggerOnRespring
                  : (gPrefs.triggerOnReboot || gPrefs.triggerOnRespring);
        if (!want) return;

        BVSetLanguage(gPrefs.language);
        gCollector = [[BVLogCollector alloc] initWithContext:gCtx prefs:gPrefs];
        gCollector.onReadySignal = ^{ atomic_store(&gReady, true); };
        [gCollector start];
        gActive = YES;
    } @catch (NSException *ex) {
        [self abortWithReason:[NSString stringWithFormat:@"exception in bootstrap: %@", ex.name] fatal:YES];
    }
}

+ (void)presentIfReady {
    if (!gActive || gShown) return;
    @try {
        gShown = YES;
        [BVSafetyManager markOverlayStarted];          // persisted BEFORE any UI exists
        gRenderer = [[BVBootRenderer alloc] initWithPrefs:gPrefs];
        if (![gRenderer show]) { [self abortWithReason:@"overlay window could not be created" fatal:YES]; return; }
        gShownAt = CFAbsoluteTimeGetCurrent();
        [BVSafetyManager markOverlayVisible];
        // Orderly SpringBoard shutdown (if it is announced): record it so the next launch does not mistake it for a crash.
        gTerminateObserver = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillTerminateNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            [BVSafetyManager markNormalTermination];
            [gRenderer teardownImmediately];
        }];

        gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(gTimer, DISPATCH_TIME_NOW, 80 * NSEC_PER_MSEC, 10 * NSEC_PER_MSEC);
        dispatch_source_set_event_handler(gTimer, ^{ [BVController tick]; });
        dispatch_resume(gTimer);
    } @catch (NSException *ex) {
        [self abortWithReason:[NSString stringWithFormat:@"exception while presenting: %@", ex.name] fatal:YES];
    }
}

+ (void)tick {
    @try {
        if (!gActive) return;
        NSArray *evs = [gCollector drainMax:200];
        if (evs.count) [gRenderer appendEvents:evs];
        uint64_t dropped = [gCollector takeNewlyDropped];
        if (dropped) [gRenderer appendNote:BVLF(@"collector.dropped", (unsigned long)dropped, BV_PENDING_CAP) level:BVLogLevelWarning];

        NSTimeInterval elapsed = CFAbsoluteTimeGetCurrent() - gShownAt;
        // Completion is decided by real state (startup signalled + animation done + log quiet), not by the animation timer.
        BOOL complete = atomic_load(&gReady) && gRenderer.animationFinished && gCollector.secondsSinceLastActivity >= 1.0;
        BOOL minOK = elapsed >= gPrefs.minDuration;
        BOOL timeout = elapsed >= gPrefs.maxDuration;
        if ((complete && minOK) || timeout) [self finishWithTimeout:timeout && !complete];
    } @catch (NSException *ex) {
        [self abortWithReason:[NSString stringWithFormat:@"exception in tick: %@", ex.name] fatal:YES];
    }
}

+ (void)finishWithTimeout:(BOOL)timedOut {
    gActive = NO;
    if (gTimer) { dispatch_source_cancel(gTimer); gTimer = nil; }
    [self removeTerminateObserver];
    NSArray *last = [gCollector drainMax:200];
    if (last.count) [gRenderer appendEvents:last];
    uint64_t dropped = [gCollector takeNewlyDropped];
    if (dropped) [gRenderer appendNote:BVLF(@"collector.dropped", (unsigned long)dropped, BV_PENDING_CAP) level:BVLogLevelWarning];
    [BVSafetyManager markOverlayFinishing];
    [gRenderer appendNote:(timedOut ? BVLF(@"end.timeout", gPrefs.maxDuration) : BVL(@"end.ready")) level:BVLogLevelInfo];
    [gCollector stop]; gCollector = nil;     // data collection ends only now, at real completion
    BVBootRenderer *r = gRenderer;
    [r dismissWithCompletion:^{
        gRenderer = nil;
        [BVSafetyManager markOverlayFinished];
        gPrefs = nil; gCtx = nil;
    }];
}
@end
