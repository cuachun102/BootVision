#import "BVLogSource.h"
// Live + buffered-history Unified Logging via the private os_activity_stream SPI, in-process (no helper daemon).
// If SpringBoard lacks the logging entitlements the stream is refused: we emit an explicit N/A line and stop.
@interface BVSourceStream : NSObject <BVLogSource>
// `enabled` comes from Settings > Advanced > "Experimental log stream" (default OFF). When NO the source only reports why.
- (instancetype)initWithEnabled:(BOOL)enabled bootTime:(NSDate *)boot;
@end
