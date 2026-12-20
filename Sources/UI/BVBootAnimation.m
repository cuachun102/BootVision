#import "BVBootAnimation.h"

@implementation BVBootAnimation {
    BVPreferences *_p; BOOL _cancelled; BOOL _finished;
}
- (instancetype)initWithPrefs:(BVPreferences *)prefs { if ((self = [super init])) _p = prefs; return self; }
- (BOOL)finished { return _finished; }
- (void)cancel { _cancelled = YES; }

- (UIViewAnimationOptions)easing {
    switch (_p.animEasing) { case 1: return UIViewAnimationOptionCurveEaseOut; case 2: return UIViewAnimationOptionCurveLinear; default: return UIViewAnimationOptionCurveEaseInOut; }
}

- (void)runWithContainer:(UIView *)container logo:(UIView *)logo logoFromCenter:(CGPoint)from logoToCenter:(CGPoint)to logoAlpha:(CGFloat)logoAlpha log:(UIView *)log extras:(NSArray<UIView *> *)extras {
    logo.alpha = 0; log.alpha = 0;
    for (UIView *v in extras) v.alpha = 0;
    BOOL custom = _p.theme == BVThemeCustom;
    logo.center = from;

    if (!custom) {   // Apple Boot: logo and log appear at the same time
        [UIView animateWithDuration:_p.animFadeIn delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            logo.alpha = logoAlpha; log.alpha = 1; for (UIView *v in extras) v.alpha = 1;
        } completion:^(BOOL f) { self->_finished = YES; }];
        return;
    }
    // Custom Boot: logo at centre -> slow move up -> log appears below
    [UIView animateWithDuration:_p.animFadeIn delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        logo.alpha = logoAlpha; for (UIView *v in extras) v.alpha = 1;
    } completion:nil];

    void (^revealLog)(void) = ^{
        if (self->_cancelled) return;
        [UIView animateWithDuration:self->_p.animFadeIn delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{ log.alpha = 1; }
                         completion:^(BOOL f) { self->_finished = YES; }];
    };
    if (!_p.animMove) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(_p.animFadeIn * NSEC_PER_SEC)), dispatch_get_main_queue(), revealLog); return; }

    NSTimeInterval d = _p.animMoveDuration;
    void (^move)(void) = ^{ logo.center = to; };
    void (^done)(BOOL) = ^(BOOL f) { revealLog(); };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((_p.animFadeIn + _p.animDelay) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self->_cancelled) return;
        if (self->_p.animEasing == 3) {
            [UIView animateWithDuration:d delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0 options:0 animations:move completion:done];
        } else {
            [UIView animateWithDuration:d delay:0 options:[self easing] animations:move completion:done];
        }
    });
}

- (void)fadeOutView:(UIView *)view completion:(void (^)(void))done {
    [UIView animateWithDuration:_p.animFadeOut delay:0 options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ view.alpha = 0; } completion:^(BOOL f) { if (done) done(); }];
}
@end
