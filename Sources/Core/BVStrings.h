// BVStrings.h - overlay strings (English / Vietnamese). Compiled in on purpose: no file lookups inside SpringBoard.
#import <Foundation/Foundation.h>

void BVSetLanguage(NSString *lang);                 // "en" | "vi"
NSString *BVL(NSString *key);                       // localized string for current language
NSString *BVLF(NSString *key, ...);   // localized format string
