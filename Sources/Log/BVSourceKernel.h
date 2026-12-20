#import "BVLogSource.h"
// Probes the kernel message buffer. On most devices a sandboxed/mobile process is refused; in that case an
// explicit "N/A" line is shown and nothing is invented.
@interface BVSourceKernel : NSObject <BVLogSource>
- (instancetype)initWithBootTime:(NSDate *)boot;
@end
