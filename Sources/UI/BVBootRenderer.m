#import "BVBootRenderer.h"
#import "BVLogView.h"
#import "BVProgressBar.h"
#import "BVBootAnimation.h"

// Window level is a user choice, NOT assumed safe. Standard sits just above alerts; "highest" is the old 1e7 behaviour.
// Neither level has been verified against Lock Screen / Control Center / notification windows on iOS 18.5.
static CGFloat BVWindowLevel(NSInteger choice) { return choice == 1 ? 10000000.0 : UIWindowLevelAlert + 1; }

@interface BVOverlayWindow : UIWindow @end
@implementation BVOverlayWindow
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e { return nil; }      // never swallow touches
- (BOOL)canBecomeKeyWindow { return NO; }
@end

@interface BVOverlayVC : UIViewController @end
@implementation BVOverlayVC
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
@end

@implementation BVBootRenderer {
    BVPreferences *_p;
    BVOverlayWindow *_window;
    UIView *_root;
    UIView *_logo;
    BVLogView *_log;
    BVProgressBar *_bar;
    BVBootAnimation *_anim;
}

- (instancetype)initWithPrefs:(BVPreferences *)prefs { if ((self = [super init])) { _p = prefs; _anim = [[BVBootAnimation alloc] initWithPrefs:prefs]; } return self; }
- (BOOL)animationFinished { return _anim.finished; }

- (UIWindowScene *)findScene {
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:[UIWindowScene class]]) return (UIWindowScene *)s;
    return nil;
}

- (UIView *)buildLogoView:(CGFloat)maxWidth {
    if (_p.theme == BVThemeApple) {
        UILabel *l = [UILabel new];
        l.text = @"\uF8FF";   // Apple logo glyph in the system font (no bundled Apple artwork)
        l.font = [UIFont systemFontOfSize:96 weight:UIFontWeightRegular];
        l.textColor = UIColor.whiteColor; [l sizeToFit]; return l;
    }
    if (_p.logoIsImage && _p.logoImageData) {
        UIImage *img = [UIImage imageWithData:_p.logoImageData];
        if (img && img.size.width > 0 && img.size.height > 0) {
            CGFloat box = _p.logoSize * 1.5, k = MIN(MIN(box / img.size.width, box / img.size.height), maxWidth / img.size.width);
            UIImageView *iv = [[UIImageView alloc] initWithImage:img];
            iv.contentMode = UIViewContentModeScaleAspectFit;
            iv.frame = CGRectMake(0, 0, img.size.width * k, img.size.height * k);
            return iv;
        }
    }
    UILabel *l = [UILabel new];
    l.text = _p.logoText.length ? _p.logoText : @"BootVision";
    l.font = [UIFont systemFontOfSize:_p.logoSize * 0.4 weight:UIFontWeightSemibold];
    l.textColor = UIColor.whiteColor; l.textAlignment = NSTextAlignmentCenter;
    l.adjustsFontSizeToFitWidth = YES; l.minimumScaleFactor = 0.3;
    CGSize s = [l sizeThatFits:CGSizeMake(maxWidth, CGFLOAT_MAX)];
    l.frame = CGRectMake(0, 0, MIN(s.width, maxWidth), s.height);
    return l;
}

- (BOOL)show {
    @try {
        CGRect b = UIScreen.mainScreen.bounds;
        UIWindowScene *scene = [self findScene];
        _window = scene ? [[BVOverlayWindow alloc] initWithWindowScene:scene] : [[BVOverlayWindow alloc] initWithFrame:b];
        _window.frame = b;
        _window.windowLevel = BVWindowLevel(_p.overlayLevel);
        _window.backgroundColor = UIColor.clearColor;
        _window.userInteractionEnabled = NO;
        // Private _setSecure: is OPT-IN (Settings > Advanced). Absent selector => silently skipped.
        SEL secure = NSSelectorFromString(@"_setSecure:");
        if (_p.overlaySecure && [_window respondsToSelector:secure]) {
            void (*setSecure)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))[_window methodForSelector:secure];
            setSecure(_window, secure, YES);
        }
        BVOverlayVC *vc = [BVOverlayVC new];
        vc.view.backgroundColor = UIColor.blackColor;
        _window.rootViewController = vc;
        _root = vc.view; _root.frame = b; _root.userInteractionEnabled = NO;
        _window.hidden = NO;                       // visible but never key: lock screen keeps its focus
        [_root layoutIfNeeded];

        UIEdgeInsets safe = _window.safeAreaInsets;
        if (safe.top < 1) safe = UIEdgeInsetsMake(48, 0, 34, 0);   // iPhone 11 notch defaults if not laid out yet
        CGFloat W = b.size.width, H = b.size.height, margin = 12;

        _logo = [self buildLogoView:W * 0.8];
        CGFloat lh = _logo.bounds.size.height, lw = _logo.bounds.size.width;
        CGFloat logoAlpha = 1, fromX = W / 2, toX = W / 2, fromY = H / 2, toY = H / 2, gap = 28;
        BOOL custom = _p.theme == BVThemeCustom;
        if (custom) {
            logoAlpha = _p.logoOpacity; gap = _p.logoLogGap;
            switch (_p.logoAlign) { case 0: toX = margin + lw / 2; break; case 2: toX = W - margin - lw / 2; break; default: toX = W / 2; }
            toX += _p.logoOffsetX; fromX = toX;
            toY = _p.animMove ? (safe.top + 24 + lh / 2) : H / 2;
            toY += _p.logoOffsetY;
        }
        [_root addSubview:_logo];

        CGFloat logTop = toY + lh / 2 + gap;
        CGFloat barH = _p.showProgress ? 3 : 0, barPad = _p.showProgress ? 10 : 0;
        CGFloat logBottom = H - safe.bottom - 8 - barH - barPad;
        logTop = MIN(logTop, logBottom - 80);
        _log = [[BVLogView alloc] initWithFrame:CGRectMake(margin, logTop, W - 2 * margin, logBottom - logTop) prefs:_p];
        [_root addSubview:_log];

        NSMutableArray *extras = [NSMutableArray array];
        if (_p.showProgress) {
            _bar = [[BVProgressBar alloc] initWithFrame:CGRectMake(W * 0.2, H - safe.bottom - 8 - barH, W * 0.6, barH)];
            [_root addSubview:_bar]; [extras addObject:_bar]; [_bar startAnimating];
        }
        [_anim runWithContainer:_root logo:_logo logoFromCenter:CGPointMake(fromX, fromY) logoToCenter:CGPointMake(toX, toY) logoAlpha:logoAlpha log:_log extras:extras];
        return YES;
    } @catch (NSException *ex) {
        BV_LOG("renderer show threw %@", ex.name);
        [self teardownImmediately];
        return NO;
    }
}

- (void)appendEvents:(NSArray<BVLogEvent *> *)events { [_log appendEvents:events]; }
- (void)appendNote:(NSString *)text level:(BVLogLevel)level { [_log appendPlainLine:text level:level]; }

- (void)cleanup {
    [_bar stopAnimating]; [_anim cancel];
    [_root.layer removeAllAnimations]; [_logo.layer removeAllAnimations]; [_log.layer removeAllAnimations];
    [_root.subviews makeObjectsPerformSelector:@selector(removeFromSuperview)];
    _window.hidden = YES; _window.rootViewController = nil; _window = nil;
    _root = nil; _logo = nil; _log = nil; _bar = nil;
}

- (void)dismissWithCompletion:(void (^)(void))completion {
    if (!_root) { if (completion) completion(); return; }
    [_anim fadeOutView:_root completion:^{ [self cleanup]; if (completion) completion(); }];
}

- (void)teardownImmediately { [self cleanup]; }
- (BOOL)isVisible { return _window != nil && !_window.hidden; }
@end
