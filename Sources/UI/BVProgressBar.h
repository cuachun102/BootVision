#import <UIKit/UIKit.h>
// Indeterminate bar only. BootVision never shows a percentage because no reliable boot progress source exists.
@interface BVProgressBar : UIView
- (void)startAnimating;
- (void)stopAnimating;
@end
