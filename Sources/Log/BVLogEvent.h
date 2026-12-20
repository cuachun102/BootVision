#import <Foundation/Foundation.h>
#import "BVDefines.h"

// One real observation. Sources fill date/process/pid/message/group (+ level hint); BVLogParser fills the rest.
@interface BVLogEvent : NSObject
@property (nonatomic, strong) NSDate *date;               // when it happened (or was observed, for snapshot sources)
@property (nonatomic) NSTimeInterval sinceBoot;           // seconds since kern.boottime, set by parser
@property (nonatomic) BVLogOrigin origin;
@property (nonatomic) BOOL dateKnown;                   // NO = original timestamp unrecoverable; `date` is nil
@property (nonatomic) BOOL originFixed;                   // YES = source decided the origin, parser must not overwrite
@property (nonatomic) BVLogLevel level;
@property (nonatomic) BVLogGroup group;
@property (nonatomic, copy) NSString *process;
@property (nonatomic) pid_t pid;
@property (nonatomic, copy) NSString *message;
@property (nonatomic, copy) NSString *code;               // extracted error/status code, if any
+ (instancetype)eventWithGroup:(BVLogGroup)group level:(BVLogLevel)level process:(NSString *)process pid:(pid_t)pid date:(NSDate *)date message:(NSString *)message;
+ (instancetype)undatedEventWithGroup:(BVLogGroup)group level:(BVLogLevel)level process:(NSString *)process pid:(pid_t)pid message:(NSString *)message;
+ (instancetype)unavailableWithGroup:(BVLogGroup)group message:(NSString *)message;   // origin = Unavailable, level = Warning
+ (instancetype)internalWithMessage:(NSString *)message;
@end
