// BVDefines.h - shared constants and logging helpers.
#import <Foundation/Foundation.h>

#define BV_VERSION          @"1.0.0"
#define BV_PREFS_DOMAIN     @"com.bootvision.tweak"
#define BV_STATE_DOMAIN     @"com.bootvision.state"
#define BV_KILLSWITCH_REL   @"/var/mobile/Library/BootVision/DISABLE"

// Our own NSLog lines are tagged so BVLogParser can drop them from the live stream (no feedback loop).
#define BV_LOG_TAG          @"[BootVision]"
#define BV_LOG(fmt, ...)    NSLog(BV_LOG_TAG @" " fmt, ##__VA_ARGS__)

typedef NS_ENUM(NSUInteger, BVLogOrigin) {
    BVLogOriginHistorical = 0,   // happened before SpringBoard started (timestamp < SpringBoard start)
    BVLogOriginLive,             // happened after SpringBoard started
    BVLogOriginUnavailable,      // a source we tried but the system refused / does not provide
    BVLogOriginInternal,         // BootVision's own status lines (rate limiting, config recovery...)
    BVLogOriginUndated           // real data whose original timestamp could not be recovered (never invented)
};

typedef NS_ENUM(NSUInteger, BVLogLevel) {
    BVLogLevelInfo = 0,
    BVLogLevelNotice,
    BVLogLevelWarning,
    BVLogLevelError
};

// Bit mask, matches the toggles in Settings > Log.
typedef NS_OPTIONS(NSUInteger, BVLogGroup) {
    BVLogGroupSystem      = 1 << 0,
    BVLogGroupProcess     = 1 << 1,
    BVLogGroupDaemon      = 1 << 2,
    BVLogGroupSpringBoard = 1 << 3,
    BVLogGroupTweak       = 1 << 4,
    BVLogGroupKernel      = 1 << 5,
    BVLogGroupStream      = 1 << 6,   // generic Unified Logging messages from other processes
    BVLogGroupInternal    = 1 << 7,
    BVLogGroupAll         = 0xFF
};

typedef NS_ENUM(NSInteger, BVTheme) { BVThemeApple = 0, BVThemeCustom = 1 };
