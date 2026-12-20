#import <Foundation/Foundation.h>
// Orchestrates one overlay lifecycle. All entry points are exception-safe and never block SpringBoard.
@interface BVController : NSObject
+ (void)bootstrapEarly;     // from %ctor: prefs, fail-safe gate, boot detection, start collecting
+ (void)presentIfReady;     // from SpringBoard didFinishLaunching: create the overlay and run the tick loop
@end
