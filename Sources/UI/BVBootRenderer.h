#import <UIKit/UIKit.h>
#import "BVPreferences.h"
#import "BVLogEvent.h"

// Builds the overlay window and both themes. The window never takes touches and never becomes key.
@interface BVBootRenderer : NSObject
@property (nonatomic, readonly) BOOL animationFinished;
- (instancetype)initWithPrefs:(BVPreferences *)prefs;
- (BOOL)show;                                          // NO if the window could not be created
- (void)appendEvents:(NSArray<BVLogEvent *> *)events;
- (void)appendNote:(NSString *)text level:(BVLogLevel)level;
- (void)dismissWithCompletion:(void (^)(void))completion;
- (BOOL)isVisible;
- (void)teardownImmediately;                           // used by fail-safe paths
@end
