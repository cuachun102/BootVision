#import "BVSourceKernel.h"
#import "BVStrings.h"
#import <sys/sysctl.h>

// Kernel lines are NEVER stamped with the current time. A timestamp is used only when the line itself starts with
// a "[ seconds.fraction]" prefix (seconds since boot); otherwise the event is emitted as undated.
@implementation BVSourceKernel {
    NSDate *_boot;
    NSRegularExpression *_prefix;
}
- (NSString *)name { return @"kernel"; }
- (instancetype)initWithBootTime:(NSDate *)boot {
    if ((self = [super init])) {
        _boot = boot;
        _prefix = [NSRegularExpression regularExpressionWithPattern:@"^\\[\\s*(\\d+(?:\\.\\d+)?)\\]\\s?" options:0 error:nil];
    }
    return self;
}
- (void)stop {}

- (void)startWithEmitter:(BVLogEmitter)emit {
    size_t len = 0;
    if (sysctlbyname("kern.msgbuf", NULL, &len, NULL, 0) != 0 || len == 0 || len > (4u << 20)) {
        int e = errno ?: ENOENT;
        emit([BVLogEvent unavailableWithGroup:BVLogGroupKernel message:BVLF(@"kernel.unavailable", strerror(e), e)]);
        return;
    }
    char *buf = calloc(1, len + 1);
    if (!buf) return;
    if (sysctlbyname("kern.msgbuf", buf, &len, NULL, 0) != 0) {
        int e = errno;
        emit([BVLogEvent unavailableWithGroup:BVLogGroupKernel message:BVLF(@"kernel.unavailable", strerror(e), e)]);
        free(buf); return;
    }
    NSString *all = [[NSString alloc] initWithBytes:buf length:len encoding:NSUTF8StringEncoding] ?: @"";
    free(buf);
    NSArray *lines = [all componentsSeparatedByString:@"\n"];
    NSUInteger start = lines.count > 200 ? lines.count - 200 : 0;   // last 200 lines only
    for (NSUInteger i = start; i < lines.count; i++) {
        NSString *l = lines[i];
        if (!l.length) continue;
        NSTextCheckingResult *m = _boot ? [_prefix firstMatchInString:l options:0 range:NSMakeRange(0, l.length)] : nil;
        if (m) {
            NSTimeInterval secs = [[l substringWithRange:[m rangeAtIndex:1]] doubleValue];
            NSString *rest = [l substringFromIndex:m.range.length];
            emit([BVLogEvent eventWithGroup:BVLogGroupKernel level:BVLogLevelInfo process:@"kernel" pid:0 date:[_boot dateByAddingTimeInterval:secs] message:rest]);
        } else {
            emit([BVLogEvent undatedEventWithGroup:BVLogGroupKernel level:BVLogLevelInfo process:@"kernel" pid:0 message:l]);
        }
    }
}
@end
