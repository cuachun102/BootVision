#import "BVLogSource.h"
// dyld images loaded in SpringBoard that live in jailbreak paths (tweaks, ElleKit). Uses the public dyld API.
@interface BVSourceImages : NSObject <BVLogSource> @end
