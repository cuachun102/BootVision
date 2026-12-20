#import <UIKit/UIKit.h>
#import "BVLogEvent.h"
#import "BVPreferences.h"

// Scrolling log. Newest line always at the bottom, each new line fades in, scrolling is continuous.
@interface BVLogView : UIView
- (instancetype)initWithFrame:(CGRect)frame prefs:(BVPreferences *)prefs;
- (void)appendEvents:(NSArray<BVLogEvent *> *)events;
- (void)appendPlainLine:(NSString *)text level:(BVLogLevel)level;
@end
