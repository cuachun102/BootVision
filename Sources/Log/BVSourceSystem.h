#import "BVLogSource.h"
#import "BVBootDetector.h"
#import "BVPreferences.h"
// One-shot facts: iOS/kernel version, boot time, SpringBoard start, boot kind, jailbreak root, ElleKit.
@interface BVSourceSystem : NSObject <BVLogSource>
- (instancetype)initWithContext:(BVBootContext *)ctx prefs:(BVPreferences *)prefs;
@end
