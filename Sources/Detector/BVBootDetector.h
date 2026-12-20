// BVBootDetector.h - classifies this SpringBoard launch (respring vs full reboot) from real kernel data.
#import <Foundation/Foundation.h>
#import <sys/types.h>

typedef NS_ENUM(NSInteger, BVBootKind) {
    BVBootKindUnknown = 0,   // no previous session recorded (first run after install)
    BVBootKindRespring,      // same kern.bootsessionuuid as the previous SpringBoard launch
    BVBootKindFullReboot     // different kern.bootsessionuuid
};

@interface BVBootContext : NSObject
@property (nonatomic) BVBootKind kind;
@property (nonatomic, copy) NSString *bootSessionUUID;
@property (nonatomic, copy) NSString *osVersion;
@property (nonatomic, copy) NSString *osBuild;
@property (nonatomic, copy) NSString *kernelVersion;
@property (nonatomic, copy) NSString *machine;
@property (nonatomic, copy) NSString *jailbreakRoot;       // nil if not resolvable
@property (nonatomic, strong) NSDate *bootTime;
@property (nonatomic, strong) NSDate *springBoardStart;
@property (nonatomic) pid_t pid;
@property (nonatomic) BOOL elleKitDetected;
@end

@interface BVBootDetector : NSObject
// Reads sysctl values and compares the boot session with the one stored by the previous launch.
// If `record` is YES the current session UUID is stored for the next launch.
+ (BVBootContext *)evaluateAndRecord:(BOOL)record;
+ (NSString *)sysctlString:(const char *)name;
@end
