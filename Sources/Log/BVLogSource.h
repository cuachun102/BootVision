#import <Foundation/Foundation.h>
#import "BVLogEvent.h"

typedef void (^BVLogEmitter)(BVLogEvent *event);   // thread-safe, callable from any queue

@protocol BVLogSource <NSObject>
@property (nonatomic, readonly) NSString *name;
- (void)startWithEmitter:(BVLogEmitter)emit;       // must return quickly; long work goes on its own queue
- (void)stop;                                      // must release timers/queues
@end
