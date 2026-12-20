#import "BVProgressBar.h"
@implementation BVProgressBar { CALayer *_track, *_bar; }
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.userInteractionEnabled = NO; self.clipsToBounds = YES;
        _track = [CALayer layer]; _track.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor; [self.layer addSublayer:_track];
        _bar = [CALayer layer]; _bar.backgroundColor = UIColor.whiteColor.CGColor; [self.layer addSublayer:_bar];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _track.frame = self.bounds; self.layer.cornerRadius = self.bounds.size.height / 2;
    _bar.frame = CGRectMake(0, 0, self.bounds.size.width * 0.3, self.bounds.size.height);
    if ([_bar animationForKey:@"slide"]) [self startAnimating];
}
- (void)startAnimating {
    [_bar removeAnimationForKey:@"slide"];
    CGFloat w = self.bounds.size.width, bw = w * 0.3;
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"position.x"];
    a.fromValue = @(-bw / 2); a.toValue = @(w + bw / 2); a.duration = 1.4; a.repeatCount = HUGE_VALF;
    a.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [_bar addAnimation:a forKey:@"slide"];
}
- (void)stopAnimating { [_bar removeAllAnimations]; }
@end
