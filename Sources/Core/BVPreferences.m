#import "BVPreferences.h"
#import <ImageIO/ImageIO.h>

#define BV_LOGO_MAX_BYTES (3u << 20)
#define BV_LOGO_MAX_PIXELS 4096

@interface BVPreferences ()
@property (nonatomic) NSUInteger recoveredValueCount;
@end

// Typed readers. Wrong type / out of range => default, counted as "recovered". Never writes back.
static id BVRaw(NSString *key) {
    CFPropertyListRef v = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)BV_PREFS_DOMAIN);
    return CFBridgingRelease(v);
}

@implementation BVPreferences

- (BOOL)boolForKey:(NSString *)key def:(BOOL)def {
    id v = BVRaw(key);
    if (!v) return def;
    if ([v isKindOfClass:[NSNumber class]]) return [v boolValue];
    self.recoveredValueCount++;
    return def;
}

- (double)doubleForKey:(NSString *)key def:(double)def min:(double)lo max:(double)hi {
    id v = BVRaw(key);
    if (!v) return def;
    if (![v isKindOfClass:[NSNumber class]]) { self.recoveredValueCount++; return def; }
    double d = [v doubleValue];
    if (isnan(d) || isinf(d)) { self.recoveredValueCount++; return def; }
    if (d < lo || d > hi) { self.recoveredValueCount++; return MIN(MAX(d, lo), hi); }
    return d;
}

- (NSInteger)intForKey:(NSString *)key def:(NSInteger)def min:(NSInteger)lo max:(NSInteger)hi {
    return (NSInteger)llround([self doubleForKey:key def:def min:lo max:hi]);
}

- (NSString *)stringForKey:(NSString *)key def:(NSString *)def {
    id v = BVRaw(key);
    if (!v) return def;
    if ([v isKindOfClass:[NSString class]]) return v;
    self.recoveredValueCount++;
    return def;
}

+ (UIColor *)colorFromHex:(NSString *)hex fallback:(UIColor *)fallback {
    if (![hex isKindOfClass:[NSString class]]) return fallback;
    NSString *s = [[hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if ([s hasPrefix:@"#"]) s = [s substringFromIndex:1];
    if (s.length != 6 && s.length != 8) return fallback;
    NSCharacterSet *bad = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEF"] invertedSet];
    if ([s rangeOfCharacterFromSet:bad].location != NSNotFound) return fallback;
    unsigned int rgba = 0;
    [[NSScanner scannerWithString:s] scanHexInt:&rgba];
    CGFloat r, g, b, a = 1;
    if (s.length == 6) {
        r = ((rgba >> 16) & 0xFF) / 255.0; g = ((rgba >> 8) & 0xFF) / 255.0; b = (rgba & 0xFF) / 255.0;
    } else {
        r = ((rgba >> 24) & 0xFF) / 255.0; g = ((rgba >> 16) & 0xFF) / 255.0; b = ((rgba >> 8) & 0xFF) / 255.0; a = (rgba & 0xFF) / 255.0;
    }
    return [UIColor colorWithRed:r green:g blue:b alpha:a];
}

- (UIColor *)colorForKey:(NSString *)key def:(NSString *)defHex {
    UIColor *fallback = [BVPreferences colorFromHex:defHex fallback:UIColor.whiteColor];
    id v = BVRaw(key);
    if (!v) return fallback;
    if (![v isKindOfClass:[NSString class]]) { self.recoveredValueCount++; return fallback; }
    UIColor *c = [BVPreferences colorFromHex:v fallback:nil];
    if (!c) { self.recoveredValueCount++; return fallback; }
    return c;
}

// Accepts only: NSData, <= 3 MB, decodable image header, <= 4096 px per side. Everything else is counted and dropped.
// Only the header is parsed (CGImageSource properties), the bitmap is not decoded here, so a hostile or corrupt value
// costs no large allocation. The raw NSData is released immediately when rejected.
- (NSData *)validatedLogoData {
    id raw = BVRaw(@"logoImageData");
    if (!raw) return nil;
    if (![raw isKindOfClass:[NSData class]]) { self.recoveredValueCount++; return nil; }
    NSData *d = raw;
    if (d.length == 0 || d.length > BV_LOGO_MAX_BYTES) { self.recoveredValueCount++; return nil; }
    CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)d, NULL);
    BOOL ok = NO;
    if (src) {
        if (CGImageSourceGetCount(src) >= 1 && CGImageSourceGetStatus(src) != kCGImageStatusInvalidData) {
            CFDictionaryRef props = CGImageSourceCopyPropertiesAtIndex(src, 0, NULL);
            if (props) {
                NSDictionary *pd = (__bridge NSDictionary *)props;
                NSInteger w = [pd[(__bridge NSString *)kCGImagePropertyPixelWidth] integerValue];
                NSInteger h = [pd[(__bridge NSString *)kCGImagePropertyPixelHeight] integerValue];
                ok = w > 0 && h > 0 && w <= BV_LOGO_MAX_PIXELS && h <= BV_LOGO_MAX_PIXELS;
                CFRelease(props);
            }
        }
        CFRelease(src);
    }
    if (!ok) { self.recoveredValueCount++; return nil; }
    return d;
}

+ (instancetype)load {
    BVPreferences *p = [BVPreferences new];
    CFPreferencesAppSynchronize((__bridge CFStringRef)BV_PREFS_DOMAIN);

    p->_enabled           = [p boolForKey:@"enabled" def:YES];
    p->_theme             = (BVTheme)[p intForKey:@"theme" def:BVThemeApple min:0 max:1];
    p->_triggerOnRespring = [p boolForKey:@"triggerOnRespring" def:YES];
    p->_triggerOnReboot   = [p boolForKey:@"triggerOnReboot" def:YES];
    p->_showProgress      = [p boolForKey:@"showProgress" def:YES];
    p->_minDuration       = [p doubleForKey:@"minDuration" def:3.0 min:1.0 max:30.0];
    p->_maxDuration       = [p doubleForKey:@"maxDuration" def:45.0 min:5.0 max:120.0];
    if (p->_maxDuration < p->_minDuration) p->_maxDuration = p->_minDuration + 5.0;
    p->_safetyThreshold   = [p intForKey:@"safetyThreshold" def:2 min:1 max:5];
    p->_streamExperimental = [p boolForKey:@"streamExperimental" def:NO];
    p->_overlayLevel      = [p intForKey:@"overlayLevel" def:0 min:0 max:1];
    p->_overlaySecure     = [p boolForKey:@"overlaySecure" def:NO];

    p->_logoIsImage       = [p intForKey:@"logoMode" def:1 min:0 max:1] == 0;
    p->_logoText          = [p stringForKey:@"logoText" def:@"BootVision"];
    if (p->_logoText.length > 64) { p->_logoText = [p->_logoText substringToIndex:64]; p.recoveredValueCount++; }
    p->_logoImageData     = [p validatedLogoData];
    p->_logoSize          = [p doubleForKey:@"logoSize" def:120 min:20 max:400];
    p->_logoOffsetX       = [p doubleForKey:@"logoOffsetX" def:0 min:-200 max:200];
    p->_logoOffsetY       = [p doubleForKey:@"logoOffsetY" def:0 min:-300 max:300];
    p->_logoOpacity       = [p doubleForKey:@"logoOpacity" def:1.0 min:0.1 max:1.0];
    p->_logoAlign         = [p intForKey:@"logoAlign" def:1 min:0 max:2];
    p->_logoLogGap        = [p doubleForKey:@"logoLogGap" def:24 min:0 max:120];

    p->_animMove          = [p boolForKey:@"animMove" def:YES];
    p->_animDelay         = [p doubleForKey:@"animDelay" def:0.8 min:0 max:5];
    p->_animMoveDuration  = [p doubleForKey:@"animMoveDuration" def:1.6 min:0.3 max:6];
    p->_animEasing        = [p intForKey:@"animEasing" def:0 min:0 max:3];
    p->_animFadeIn        = [p doubleForKey:@"animFadeIn" def:0.6 min:0.1 max:3];
    p->_animFadeOut       = [p doubleForKey:@"animFadeOut" def:0.6 min:0.1 max:3];

    BVLogGroup g = BVLogGroupInternal;
    if ([p boolForKey:@"logShowSystem" def:YES])      g |= BVLogGroupSystem;
    if ([p boolForKey:@"logShowProcesses" def:YES])   g |= BVLogGroupProcess;
    if ([p boolForKey:@"logShowDaemons" def:YES])     g |= BVLogGroupDaemon;
    if ([p boolForKey:@"logShowSpringBoard" def:YES]) g |= BVLogGroupSpringBoard;
    if ([p boolForKey:@"logShowTweaks" def:YES])      g |= BVLogGroupTweak;
    if ([p boolForKey:@"logShowKernel" def:YES])      g |= BVLogGroupKernel;
    if ([p boolForKey:@"logShowStream" def:YES])      g |= BVLogGroupStream;
    p->_enabledGroups = g;
    p->_logFontSize       = [p doubleForKey:@"logFontSize" def:9 min:7 max:14];
    p->_logScrollDuration = [p doubleForKey:@"logScrollDuration" def:0.12 min:0.02 max:0.5];
    p->_logMaxLines       = [p intForKey:@"logMaxLines" def:300 min:50 max:1000];
    p->_colorText         = [p colorForKey:@"colorText" def:@"#FFFFFF"];
    p->_colorError        = [p colorForKey:@"colorError" def:@"#FF3B30"];
    p->_colorWarning      = [p colorForKey:@"colorWarning" def:@"#FFD60A"];
    p->_colorUnavailable  = [p colorForKey:@"colorUnavailable" def:@"#FF9F0A"];

    NSString *lang = [p stringForKey:@"language" def:nil];
    if (lang && ![lang isEqualToString:@"en"] && ![lang isEqualToString:@"vi"]) p.recoveredValueCount++;
    if (![lang isEqualToString:@"en"] && ![lang isEqualToString:@"vi"]) {
        NSString *sys = NSLocale.preferredLanguages.firstObject ?: @"en";
        lang = [sys hasPrefix:@"vi"] ? @"vi" : @"en";
    }
    p->_language = lang;
    return p;
}

@end
