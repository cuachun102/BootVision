#import "BVRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <PhotosUI/PhotosUI.h>

#define BVDOM @"com.bootvision.tweak"
#define BVSTATE  @"com.bootvision.state"

@interface BVRootListController () <PHPickerViewControllerDelegate>
@end

@implementation BVRootListController {
    NSBundle *_langBundle;
}

#pragma mark - Language

static NSString *BVSavedLanguage(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)BVDOM);
    id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("language"), (__bridge CFStringRef)BVDOM));
    if ([v isKindOfClass:[NSString class]] && ([v isEqualToString:@"en"] || [v isEqualToString:@"vi"])) return v;
    return [(NSLocale.preferredLanguages.firstObject ?: @"en") hasPrefix:@"vi"] ? @"vi" : @"en";
}

- (NSString *)L:(NSString *)key {
    if (!key) return nil;
    NSBundle *b = _langBundle ?: [NSBundle bundleForClass:self.class];
    return [b localizedStringForKey:key value:key table:@"BVLocalizable"];
}

- (void)loadLanguageBundle {
    NSBundle *base = [NSBundle bundleForClass:self.class];
    NSString *path = [base pathForResource:BVSavedLanguage() ofType:@"lproj"];
    _langBundle = path ? [NSBundle bundleWithPath:path] : base;
}

#pragma mark - Specifiers

- (NSArray *)specifiers {
    if (!_specifiers) {
        [self loadLanguageBundle];
        NSMutableArray *specs = [[self loadSpecifiersFromPlistName:@"Root" target:self] mutableCopy];
        for (PSSpecifier *s in specs) {
            if (s.name) s.name = [self L:s.name];
            NSString *footer = [s propertyForKey:@"footerText"];
            if (footer) [s setProperty:[self L:footer] forKey:@"footerText"];
            NSArray *titles = [s propertyForKey:@"validTitles"];
            if (titles) {
                NSMutableArray *t = [NSMutableArray array];
                for (NSString *x in titles) [t addObject:[self L:x]];
                [s setProperty:t forKey:@"validTitles"];
                NSMutableDictionary *td = [NSMutableDictionary dictionary];
                NSArray *vals = [s propertyForKey:@"validValues"];
                for (NSUInteger i = 0; i < vals.count && i < t.count; i++) td[vals[i]] = t[i];
                s.titleDictionary = td;
                s.shortTitleDictionary = td;
            }
        }
        _specifiers = specs;
    }
    return _specifiers;
}

- (void)viewDidLoad { [super viewDidLoad]; [self loadLanguageBundle]; self.title = @"BootVision"; }

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)spec {
    [super setPreferenceValue:value specifier:spec];
    if ([spec.properties[@"key"] isEqualToString:@"language"]) {
        _specifiers = nil;                  // rebuild with the new language
        [self reloadSpecifiers];
    }
}

#pragma mark - Status getters

- (id)failsafeStatus:(PSSpecifier *)spec {
    CFPreferencesAppSynchronize((__bridge CFStringRef)BVSTATE);
    id dis = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("autoDisabled"), (__bridge CFStringRef)BVSTATE));
    id strikes = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("strikes"), (__bridge CFStringRef)BVSTATE));
    if ([dis boolValue]) return [NSString stringWithFormat:[self L:@"Auto-disabled after %ld failed launch(es). Tap Reset."], (long)[strikes integerValue]];
    return [self L:@"OK (active)"];
}

- (id)versionString:(PSSpecifier *)spec { return @"1.0.0"; }

#pragma mark - Actions

- (void)toast:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:[self L:msg] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:[self L:@"OK"] style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)pickLogoImage {
    PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
    cfg.filter = [PHPickerFilter imagesFilter];
    cfg.selectionLimit = 1;
    PHPickerViewController *vc = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    vc.delegate = self;
    [self presentViewController:vc animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *r = results.firstObject;
    if (!r || ![r.itemProvider canLoadObjectOfClass:[UIImage class]]) return;
    [r.itemProvider loadObjectOfClass:[UIImage class] completionHandler:^(id obj, NSError *err) {
        UIImage *img = [obj isKindOfClass:[UIImage class]] ? obj : nil;
        NSData *png = img ? [self pngDataForLogo:img] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!png) { [self toast:@"Image is too large or unreadable."]; return; }
            CFPreferencesSetAppValue(CFSTR("logoImageData"), (__bridge CFDataRef)png, (__bridge CFStringRef)BVDOM);
            CFPreferencesSetAppValue(CFSTR("logoMode"), (__bridge CFNumberRef)@0, (__bridge CFStringRef)BVDOM);
            CFPreferencesAppSynchronize((__bridge CFStringRef)BVDOM);
            [self reloadSpecifiers];
            [self toast:@"Logo image saved."];
        });
    }];
}

// Downscales (max 768 px, then 512, then 320) until the PNG is <= 2 MB; keeps alpha.
- (NSData *)pngDataForLogo:(UIImage *)img {
    for (NSNumber *m in @[@768, @512, @320]) {
        CGFloat maxDim = m.doubleValue, k = MIN(1.0, maxDim / MAX(img.size.width, img.size.height));
        CGSize sz = CGSizeMake(MAX(1, floor(img.size.width * k)), MAX(1, floor(img.size.height * k)));
        UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat preferredFormat]; f.scale = 1; f.opaque = NO;
        UIImage *scaled = [[[UIGraphicsImageRenderer alloc] initWithSize:sz format:f] imageWithActions:^(UIGraphicsImageRendererContext *c) { [img drawInRect:(CGRect){CGPointZero, sz}]; }];
        NSData *d = UIImagePNGRepresentation(scaled);
        if (d && d.length <= (2u << 20)) return d;
    }
    return nil;
}

- (void)clearLogoImage {
    CFPreferencesSetAppValue(CFSTR("logoImageData"), NULL, (__bridge CFStringRef)BVDOM);
    CFPreferencesAppSynchronize((__bridge CFStringRef)BVDOM);
    [self toast:@"Logo image removed."];
}

- (void)confirm:(NSString *)title message:(NSString *)msg action:(void (^)(void))action {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[self L:title] message:[self L:msg] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:[self L:@"Cancel"] style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:[self L:@"Reset"] style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { action(); }]];
    [self presentViewController:a animated:YES completion:nil];
}

// Clears ONLY com.bootvision.state (crash-protection history). User settings are not touched.
- (void)resetFailsafe {
    [self confirm:@"Reset fail-safe?" message:@"Clears crash-protection history. If BootVision was auto-disabled after a crash it will run again at the next respring. Your settings are kept." action:^{
        for (NSString *k in @[@"phase", @"phaseSince", @"phaseBoot", @"normalExit", @"strikes", @"unknownCount", @"interrupts", @"autoDisabled", @"autoDisabledReason", @"launches", @"inFlight", @"inFlightSince"])
            CFPreferencesSetAppValue((__bridge CFStringRef)k, NULL, (__bridge CFStringRef)BVSTATE);
        CFPreferencesAppSynchronize((__bridge CFStringRef)BVSTATE);
        [self reloadSpecifiers];
        [self toast:@"Fail-safe reset."];
    }];
}

// Clears ONLY com.bootvision.tweak (user settings). The fail-safe state domain is deliberately left alone.
- (void)resetSettings {
    [self confirm:@"Reset settings?" message:@"Restores all options to defaults and removes the chosen logo image. Fail-safe history is NOT changed." action:^{
        CFArrayRef keys = CFPreferencesCopyKeyList((__bridge CFStringRef)BVDOM, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (keys) {
            CFPreferencesSetMultiple(NULL, keys, (__bridge CFStringRef)BVDOM, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
            CFRelease(keys);
        }
        CFPreferencesAppSynchronize((__bridge CFStringRef)BVDOM);
        self->_specifiers = nil; [self reloadSpecifiers];
        [self toast:@"Settings reset."];
    }];
}
@end
