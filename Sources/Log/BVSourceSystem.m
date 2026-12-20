#import "BVSourceSystem.h"
#import "BVStrings.h"

@implementation BVSourceSystem { BVBootContext *_c; BVPreferences *_p; }
- (NSString *)name { return @"system"; }
- (instancetype)initWithContext:(BVBootContext *)ctx prefs:(BVPreferences *)prefs { if ((self = [super init])) { _c = ctx; _p = prefs; } return self; }
- (void)stop {}

- (void)startWithEmitter:(BVLogEmitter)emit {
    BVBootContext *c = _c;
    NSDate *now = [NSDate date];
    #define EV(G, L, D, ...) emit([BVLogEvent eventWithGroup:G level:L process:@"BootVision" pid:c.pid date:D message:[NSString stringWithFormat:__VA_ARGS__]])
    if (c.bootTime) EV(BVLogGroupSystem, BVLogLevelInfo, c.bootTime, BVL(@"sys.boottime"), c.bootSessionUUID);
    EV(BVLogGroupKernel, BVLogLevelInfo, c.bootTime ?: now, BVL(@"sys.kernel"), c.kernelVersion);
    EV(BVLogGroupSystem, BVLogLevelInfo, c.bootTime ?: now, BVL(@"sys.ios"), c.osVersion, c.osBuild);
    EV(BVLogGroupSystem, BVLogLevelInfo, c.bootTime ?: now, BVL(@"sys.device"), c.machine);
    EV(BVLogGroupSpringBoard, BVLogLevelInfo, c.springBoardStart, BVL(@"sys.sbstart"), (int)c.pid);
    NSString *kindKey = c.kind == BVBootKindRespring ? @"sys.bootkind.respring" : c.kind == BVBootKindFullReboot ? @"sys.bootkind.reboot" : @"sys.bootkind.unknown";
    EV(BVLogGroupSystem, BVLogLevelNotice, now, @"%@", BVL(kindKey));
    if (c.jailbreakRoot) EV(BVLogGroupSystem, BVLogLevelInfo, now, BVL(@"sys.jbroot"), c.jailbreakRoot);
    else EV(BVLogGroupSystem, BVLogLevelWarning, now, @"%@", BVL(@"sys.jbroot.none"));
    EV(BVLogGroupTweak, c.elleKitDetected ? BVLogLevelInfo : BVLogLevelWarning, now, @"%@", BVL(c.elleKitDetected ? @"sys.ellekit.yes" : @"sys.ellekit.no"));
    EV(BVLogGroupTweak, BVLogLevelInfo, now, BVL(@"sys.bootvision"), BV_VERSION);
    if (_p.recoveredValueCount) emit([BVLogEvent internalWithMessage:BVLF(@"cfg.recovered", (unsigned long)_p.recoveredValueCount)]);
    #undef EV
}
@end
