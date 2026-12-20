// BootVision - entry point. Hooks nothing except SpringBoard's launch-finished callback.
#import <UIKit/UIKit.h>
#import "BVController.h"

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)application {
    %orig;   // never delay SpringBoard: run the original first, present on the next runloop turn
    dispatch_async(dispatch_get_main_queue(), ^{ [BVController presentIfReady]; });
}
%end

%ctor {
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        %init;
        [BVController bootstrapEarly];
    }
}
