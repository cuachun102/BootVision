#import "BVLogEvent.h"
@implementation BVLogEvent
+ (instancetype)eventWithGroup:(BVLogGroup)group level:(BVLogLevel)level process:(NSString *)process pid:(pid_t)pid date:(NSDate *)date message:(NSString *)message {
    BVLogEvent *e = [BVLogEvent new];
    e.group = group; e.level = level; e.process = process; e.pid = pid;
    e.date = date ?: [NSDate date]; e.dateKnown = YES; e.message = message ?: @"";
    return e;
}
+ (instancetype)undatedEventWithGroup:(BVLogGroup)group level:(BVLogLevel)level process:(NSString *)process pid:(pid_t)pid message:(NSString *)message {
    BVLogEvent *e = [BVLogEvent new];
    e.group = group; e.level = level; e.process = process; e.pid = pid;
    e.date = nil; e.dateKnown = NO; e.message = message ?: @"";
    e.origin = BVLogOriginUndated; e.originFixed = YES;
    return e;
}
+ (instancetype)unavailableWithGroup:(BVLogGroup)group message:(NSString *)message {
    BVLogEvent *e = [self eventWithGroup:group level:BVLogLevelWarning process:@"BootVision" pid:getpid() date:nil message:message];
    e.origin = BVLogOriginUnavailable; e.originFixed = YES;
    return e;
}
+ (instancetype)internalWithMessage:(NSString *)message {
    BVLogEvent *e = [self eventWithGroup:BVLogGroupInternal level:BVLogLevelNotice process:@"BootVision" pid:getpid() date:nil message:message];
    e.origin = BVLogOriginInternal; e.originFixed = YES;
    return e;
}
@end
