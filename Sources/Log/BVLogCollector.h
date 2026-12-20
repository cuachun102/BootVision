#import <Foundation/Foundation.h>
#import "BVLogEvent.h"
#import "BVBootDetector.h"
#import "BVPreferences.h"
#import "BVSourceSpringBoard.h"

#define BV_PENDING_CAP 5000

// Owns the sources. Thread-safe ingest, parsed + ordered batches out via -drainMax:.
@interface BVLogCollector : NSObject
// Seconds since ANY source delivered an event (retained, filtered or dropped). Dropping never looks like idleness.
@property (nonatomic, readonly) NSTimeInterval secondsSinceLastActivity;
@property (nonatomic, readonly) uint64_t droppedTotal;            // events discarded because the ingest queue was full
@property (nonatomic, copy) void (^onReadySignal)(void);
- (instancetype)initWithContext:(BVBootContext *)ctx prefs:(BVPreferences *)prefs;
- (void)start;
- (void)stop;                                 // stops every source and drops queued data
- (NSArray<BVLogEvent *> *)drainMax:(NSUInteger)max;
- (uint64_t)takeNewlyDropped;                 // dropped since the previous call (for UI reporting)
@end
