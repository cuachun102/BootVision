#import "BVBootDetector.h"
#import <UIKit/UIKit.h>
#import "BVDefines.h"
#import <sys/sysctl.h>
#import <mach-o/dyld.h>
#import <roothide.h>

@implementation BVBootContext
@end

@implementation BVBootDetector

+ (NSString *)sysctlString:(const char *)name {
    size_t len = 0;
    if (sysctlbyname(name, NULL, &len, NULL, 0) != 0 || len == 0 || len > 4096) return nil;
    char *buf = calloc(1, len + 1);
    if (!buf) return nil;
    NSString *s = nil;
    if (sysctlbyname(name, buf, &len, NULL, 0) == 0) s = [NSString stringWithUTF8String:buf];
    free(buf);
    return s;
}

static NSDate *BVBootTime(void) {
    struct timeval tv; size_t len = sizeof(tv);
    int mib[2] = { CTL_KERN, KERN_BOOTTIME };
    if (sysctl(mib, 2, &tv, &len, NULL, 0) != 0 || tv.tv_sec == 0) return nil;
    return [NSDate dateWithTimeIntervalSince1970:tv.tv_sec + tv.tv_usec / 1e6];
}

static NSDate *BVProcessStart(pid_t pid) {
    struct kinfo_proc kp; size_t len = sizeof(kp);
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, pid };
    memset(&kp, 0, sizeof(kp));
    if (sysctl(mib, 4, &kp, &len, NULL, 0) != 0 || len == 0) return nil;
    struct timeval tv = kp.kp_proc.p_un.__p_starttime;
    if (tv.tv_sec == 0) return nil;
    return [NSDate dateWithTimeIntervalSince1970:tv.tv_sec + tv.tv_usec / 1e6];
}

static BOOL BVHasImage(const char *needle) {
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *p = _dyld_get_image_name(i);
        if (p && strcasestr(p, needle)) return YES;
    }
    return NO;
}

+ (BVBootContext *)evaluateAndRecord:(BOOL)record {
    BVBootContext *c = [BVBootContext new];
    c.pid = getpid();
    c.bootSessionUUID = [self sysctlString:"kern.bootsessionuuid"] ?: @"";
    c.osVersion = [self sysctlString:"kern.osproductversion"] ?: UIDevice.currentDevice.systemVersion;
    c.osBuild = [self sysctlString:"kern.osversion"] ?: @"?";
    NSString *kv = [self sysctlString:"kern.version"] ?: @"unknown";
    c.kernelVersion = [[kv componentsSeparatedByString:@"\n"] firstObject];
    c.machine = [self sysctlString:"hw.machine"] ?: @"unknown";
    c.bootTime = BVBootTime();
    c.springBoardStart = BVProcessStart(c.pid) ?: [NSDate date];
    c.elleKitDetected = BVHasImage("ellekit") || BVHasImage("libsubstrate");

    NSString *root = jbroot(@"/");
    c.jailbreakRoot = (root.length > 0 && ![root isEqualToString:@"/"]) ? root : nil;

    CFStringRef dom = (__bridge CFStringRef)BV_STATE_DOMAIN;
    NSString *prev = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("lastBootSession"), dom));
    if (![prev isKindOfClass:[NSString class]] || prev.length == 0 || c.bootSessionUUID.length == 0) {
        c.kind = BVBootKindUnknown;
    } else {
        c.kind = [prev isEqualToString:c.bootSessionUUID] ? BVBootKindRespring : BVBootKindFullReboot;
    }
    if (record && c.bootSessionUUID.length) {
        CFPreferencesSetAppValue(CFSTR("lastBootSession"), (__bridge CFStringRef)c.bootSessionUUID, dom);
        CFPreferencesAppSynchronize(dom);
    }
    return c;
}

@end
