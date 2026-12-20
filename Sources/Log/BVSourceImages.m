#import "BVSourceImages.h"
#import "BVStrings.h"
#import <mach-o/dyld.h>

static BOOL BVIsJBPath(const char *p) {
    return p && (strstr(p, "/DynamicLibraries/") || strstr(p, ".jbroot") || strstr(p, "TweakInject") ||
                 strcasestr(p, "ellekit") || strcasestr(p, "libsubstrate") || strstr(p, "/Library/MobileSubstrate/"));
}

@implementation BVSourceImages
- (NSString *)name { return @"images"; }
- (void)stop {}
- (void)startWithEmitter:(BVLogEmitter)emit {
    uint32_t n = _dyld_image_count(), jb = 0;
    NSDate *now = [NSDate date];
    for (uint32_t i = 0; i < n; i++) {
        const char *p = _dyld_get_image_name(i);
        if (!BVIsJBPath(p)) continue;
        jb++;
        NSString *file = [[NSString stringWithUTF8String:p] lastPathComponent];
        emit([BVLogEvent eventWithGroup:BVLogGroupTweak level:BVLogLevelInfo process:@"SpringBoard" pid:getpid() date:now message:BVLF(@"img.loaded", file)]);
    }
    emit([BVLogEvent eventWithGroup:BVLogGroupTweak level:BVLogLevelInfo process:@"SpringBoard" pid:getpid() date:now message:BVLF(@"img.summary", n, jb)]);
}
@end
