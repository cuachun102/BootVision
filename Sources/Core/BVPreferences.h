// BVPreferences.h - immutable snapshot of user settings, read ONCE per SpringBoard launch.
// Settings changes therefore apply from the next respring (as required).
#import <UIKit/UIKit.h>
#import "BVDefines.h"

@interface BVPreferences : NSObject

@property (nonatomic, readonly) BOOL enabled;
@property (nonatomic, readonly) BVTheme theme;
@property (nonatomic, readonly) BOOL triggerOnRespring;
@property (nonatomic, readonly) BOOL triggerOnReboot;
@property (nonatomic, readonly) BOOL showProgress;
@property (nonatomic, readonly) NSTimeInterval minDuration;   // minimum time the overlay stays on screen
@property (nonatomic, readonly) NSTimeInterval maxDuration;   // hard cap (safety)
@property (nonatomic, readonly) NSInteger safetyThreshold;
@property (nonatomic, readonly) BOOL streamExperimental;      // private os_activity_stream SPI; default OFF
@property (nonatomic, readonly) NSInteger overlayLevel;       // 0 = standard (UIWindowLevelAlert + 1), 1 = highest (1e7)
@property (nonatomic, readonly) BOOL overlaySecure;           // use private -[UIWindow _setSecure:] if present; default OFF

// Logo (Custom Boot)
@property (nonatomic, readonly) BOOL logoIsImage;
@property (nonatomic, readonly, copy) NSString *logoText;
@property (nonatomic, readonly, strong) NSData *logoImageData;
@property (nonatomic, readonly) CGFloat logoSize;
@property (nonatomic, readonly) CGFloat logoOffsetX;
@property (nonatomic, readonly) CGFloat logoOffsetY;
@property (nonatomic, readonly) CGFloat logoOpacity;
@property (nonatomic, readonly) NSInteger logoAlign;          // 0 left, 1 center, 2 right
@property (nonatomic, readonly) CGFloat logoLogGap;

// Animation
@property (nonatomic, readonly) BOOL animMove;
@property (nonatomic, readonly) NSTimeInterval animDelay;
@property (nonatomic, readonly) NSTimeInterval animMoveDuration;
@property (nonatomic, readonly) NSInteger animEasing;         // 0 easeInOut, 1 easeOut, 2 linear, 3 spring
@property (nonatomic, readonly) NSTimeInterval animFadeIn;
@property (nonatomic, readonly) NSTimeInterval animFadeOut;

// Log
@property (nonatomic, readonly) BVLogGroup enabledGroups;
@property (nonatomic, readonly) CGFloat logFontSize;
@property (nonatomic, readonly) NSTimeInterval logScrollDuration;
@property (nonatomic, readonly) NSInteger logMaxLines;
@property (nonatomic, readonly, strong) UIColor *colorText;
@property (nonatomic, readonly, strong) UIColor *colorError;
@property (nonatomic, readonly, strong) UIColor *colorWarning;
@property (nonatomic, readonly, strong) UIColor *colorUnavailable;

// Language: "en" or "vi"
@property (nonatomic, readonly, copy) NSString *language;

// Number of stored values that were invalid and replaced by defaults (user data is NOT rewritten).
@property (nonatomic, readonly) NSUInteger recoveredValueCount;

+ (instancetype)load;
+ (UIColor *)colorFromHex:(NSString *)hex fallback:(UIColor *)fallback;

@end
