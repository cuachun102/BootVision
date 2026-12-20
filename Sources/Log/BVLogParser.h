#import <Foundation/Foundation.h>
#import "BVLogEvent.h"


// Classifies events (origin/level/code), drops exact duplicates and disabled groups.
@interface BVLogParser : NSObject
- (instancetype)initWithBootTime:(NSDate *)bootTime springBoardStart:(NSDate *)sbStart enabledGroups:(BVLogGroup)groups;
- (BVLogEvent *)process:(BVLogEvent *)raw;   // nil => filtered
@end
