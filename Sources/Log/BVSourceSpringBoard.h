#import "BVLogSource.h"
// SpringBoard lifecycle: public UIKit notifications + Darwin notifications posted by SpringBoard.
@interface BVSourceSpringBoard : NSObject <BVLogSource>
@property (nonatomic, copy) void (^onReadySignal)(void);   // startup finished / lock screen state seen
@end
