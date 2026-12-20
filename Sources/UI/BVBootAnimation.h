#import <UIKit/UIKit.h>
#import "BVPreferences.h"

// Sequences: fade-in, (Custom) logo move + log reveal, fade-out. Owns no views, only animates the ones it is given.
@interface BVBootAnimation : NSObject
@property (nonatomic, readonly) BOOL finished;   // fade-in (and, for Custom, the move) completed
- (instancetype)initWithPrefs:(BVPreferences *)prefs;
// Apple: logo + log fade in together. Custom: logo fades in at centre, moves up, then log fades in below it.
- (void)runWithContainer:(UIView *)container logo:(UIView *)logo logoFromCenter:(CGPoint)from logoToCenter:(CGPoint)to logoAlpha:(CGFloat)logoAlpha log:(UIView *)log extras:(NSArray<UIView *> *)extras;
- (void)fadeOutView:(UIView *)view completion:(void (^)(void))done;
- (void)cancel;
@end
