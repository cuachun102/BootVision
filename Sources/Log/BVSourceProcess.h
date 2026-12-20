#import "BVLogSource.h"
// Process starts/exits from sysctl(KERN_PROC_ALL) with the kernel's real start timestamps.
// First scan = BASELINE (processes already running are reported as such, never as new launches).
// Later scans report genuinely new processes and exits. Polling only runs while the overlay is alive.
@interface BVSourceProcess : NSObject <BVLogSource>
- (instancetype)initWithBootTime:(NSDate *)boot;
@end
