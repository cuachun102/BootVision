// BVSafetyManager.h - fail-safe. Decides BEFORE any UI/collector is created whether the overlay may run.
#import <Foundation/Foundation.h>

// Overlay lifecycle persisted across launches. A launch that finds a non-idle phase knows SpringBoard stopped mid-lifecycle.
typedef NS_ENUM(NSInteger, BVPhase) { BVPhaseIdle = 0, BVPhaseStarting, BVPhaseVisible, BVPhaseFinishing, BVPhaseCompleted };

@interface BVSafetyDecision : NSObject
@property (nonatomic) BOOL allowed;
@property (nonatomic, copy) NSString *reason;     // English, goes to NSLog only
@end

@interface BVSafetyManager : NSObject
+ (BVSafetyDecision *)evaluateAtLaunchWithThreshold:(NSInteger)threshold;
+ (void)markOverlayStarted;       // phase=starting, persisted BEFORE the window is created
+ (void)markOverlayVisible;       // window created and on screen
+ (void)markOverlayFinishing;     // fade-out begun
+ (void)markOverlayFinished;      // phase=completed: clears strikes
+ (void)markNormalTermination;    // SpringBoard is shutting down in an orderly way (best effort)
+ (void)markFatal:(NSString *)reason;   // tweak-detected failure: auto-disable overlay (user prefs untouched)
+ (void)resetFailsafe;            // clears ONLY the safety state (never touches user settings)
+ (NSDictionary *)currentState;   // for Settings display
@end
