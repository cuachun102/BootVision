#import "BVSafetyManager.h"
#import "BVDefines.h"
#import "BVBootDetector.h"
#import <unistd.h>
#import <roothide.h>

@implementation BVSafetyDecision @end

static CFStringRef Dom(void) { return (__bridge CFStringRef)BV_STATE_DOMAIN; }
static id Get(NSString *k) { return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, Dom())); }
static void Set(NSString *k, id v) { CFPreferencesSetAppValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, Dom()); }
static void Sync(void) { CFPreferencesAppSynchronize(Dom()); }
static NSString *const kPhaseNames[] = { @"idle", @"starting", @"visible", @"finishing", @"completed" };

typedef NS_ENUM(NSInteger, BVCrashEvidence) { BVEvidenceConfirmed, BVEvidenceNone, BVEvidenceUnknown };

@implementation BVSafetyManager

+ (BVSafetyDecision *)decide:(BOOL)allowed why:(NSString *)why {
    BVSafetyDecision *d = [BVSafetyDecision new]; d.allowed = allowed; d.reason = why; return d;
}

static BVPhase PhaseFromString(id v) {
    if (![v isKindOfClass:[NSString class]]) return BVPhaseIdle;
    for (int i = 0; i <= BVPhaseCompleted; i++) if ([v isEqualToString:kPhaseNames[i]]) return (BVPhase)i;
    return BVPhaseIdle;   // unknown string = corrupt state, treated as no interrupted lifecycle
}

// Real evidence of a SpringBoard crash: a crash report written at/after the lifecycle began.
// Confirmed = report found. None = directory readable and no report. Unknown = directory not readable from SpringBoard.
+ (BVCrashEvidence)crashEvidenceSince:(NSDate *)since {
    NSArray *dirs = @[ @"/var/mobile/Library/Logs/CrashReporter", @"/private/var/mobile/Library/Logs/CrashReporter" ];
    BOOL readable = NO;
    for (NSString *dir in dirs) {
        NSError *err = nil;
        NSArray *names = [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:&err];
        if (!names) continue;
        readable = YES;
        for (NSString *n in names) {
            if (![n hasPrefix:@"SpringBoard"]) continue;
            if (!([n hasSuffix:@".ips"] || [n hasSuffix:@".crash"] || [n containsString:@".ips."])) continue;
            NSDictionary *a = [NSFileManager.defaultManager attributesOfItemAtPath:[dir stringByAppendingPathComponent:n] error:nil];
            NSDate *m = a[NSFileModificationDate];
            if (m && [m timeIntervalSinceDate:since] >= -2) return BVEvidenceConfirmed;
        }
    }
    return readable ? BVEvidenceNone : BVEvidenceUnknown;
}

+ (NSMutableArray<NSNumber *> *)recentTimestamps:(NSString *)key window:(NSTimeInterval)w add:(BOOL)add {
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    NSMutableArray *out = [NSMutableArray array];
    id old = Get(key);
    if ([old isKindOfClass:[NSArray class]]) for (id n in old) if ([n isKindOfClass:[NSNumber class]] && now - [n doubleValue] < w && now - [n doubleValue] >= 0) [out addObject:n];
    if (add) { [out addObject:@(now)]; while (out.count > 8) [out removeObjectAtIndex:0]; }
    Set(key, out);
    return out;
}

+ (BVSafetyDecision *)evaluateAtLaunchWithThreshold:(NSInteger)threshold {
    threshold = MAX(1, threshold);

    // 1) manual kill switch
    NSString *ks = jbroot(BV_KILLSWITCH_REL);
    if (ks.length && access(ks.fileSystemRepresentation, F_OK) == 0) return [self decide:NO why:@"kill-switch file present"];

    // 2) crash-loop guard: >= 3 SpringBoard launches within 60 s (cause unknown, never counted as a tweak strike)
    BOOL rapid = [self recentTimestamps:@"launches" window:60 add:YES].count >= 3;

    // 3) permanent auto-disable until the user resets it
    if ([Get(@"autoDisabled") isKindOfClass:[NSNumber class]] && [Get(@"autoDisabled") boolValue]) {
        Sync();
        return [self decide:NO why:[NSString stringWithFormat:@"auto-disabled: %@", Get(@"autoDisabledReason") ?: @"previous failure"]];
    }

    // 4) recover an interrupted lifecycle
    BVPhase phase = PhaseFromString(Get(@"phase"));
    BOOL interrupted = phase == BVPhaseStarting || phase == BVPhaseVisible || phase == BVPhaseFinishing;
    NSString *skipReason = nil;
    if (interrupted) {
        NSDate *since = Get(@"phaseSince");
        NSString *phaseBoot = Get(@"phaseBoot");
        NSString *nowBoot = [BVBootDetector sysctlString:"kern.bootsessionuuid"] ?: @"";
        BOOL normalExit = [Get(@"normalExit") isKindOfClass:[NSNumber class]] && [Get(@"normalExit") boolValue];
        Set(@"phase", nil); Set(@"phaseSince", nil); Set(@"phaseBoot", nil); Set(@"normalExit", nil);

        if (![since isKindOfClass:[NSDate class]] || [since timeIntervalSinceNow] > 5 || ![phaseBoot isKindOfClass:[NSString class]]) {
            // corrupt/untrusted record: recover to idle without blaming anything
        } else if (nowBoot.length && ![phaseBoot isEqualToString:nowBoot]) {
            // device rebooted/shut down mid-lifecycle: not a tweak failure
        } else if (normalExit) {
            // SpringBoard announced an orderly termination
        } else {
            BVCrashEvidence ev = [self crashEvidenceSince:since];
            if (ev == BVEvidenceNone) {
                // readable crash directory without a SpringBoard report: ordinary termination (respring). Only a burst of these counts.
                if ([self recentTimestamps:@"interrupts" window:600 add:YES].count >= 3) ev = BVEvidenceUnknown;
            }
            if (ev == BVEvidenceConfirmed) {
                NSInteger strikes = [Get(@"strikes") integerValue] + 1;
                Set(@"strikes", @(strikes));
                if (strikes >= threshold) {
                    Set(@"autoDisabled", @YES);
                    Set(@"autoDisabledReason", [NSString stringWithFormat:@"SpringBoard crashed %ld time(s) during the overlay lifecycle (crash report found)", (long)strikes]);
                    Sync();
                    return [self decide:NO why:@"confirmed crash threshold reached; overlay auto-disabled"];
                }
                skipReason = @"confirmed SpringBoard crash during previous overlay; skipping this launch once";
            } else if (ev == BVEvidenceUnknown) {
                NSInteger unk = [Get(@"unknownCount") integerValue] + 1;
                Set(@"unknownCount", @(unk));
                if (unk >= threshold + 2) {
                    Set(@"autoDisabled", @YES);
                    Set(@"autoDisabledReason", [NSString stringWithFormat:@"%ld interrupted overlays with no way to rule out a crash", (long)unk]);
                    Sync();
                    return [self decide:NO why:@"repeated unexplained interruptions; overlay auto-disabled"];
                }
                skipReason = @"previous overlay interrupted and cause could not be determined; skipping this launch once";
            }
        }
    }
    Sync();
    if (skipReason) return [self decide:NO why:skipReason];
    if (rapid) return [self decide:NO why:@"rapid SpringBoard restarts detected; skipping overlay"];
    return [self decide:YES why:@"ok"];
}

+ (void)setPhase:(BVPhase)p {
    Set(@"phase", kPhaseNames[p]);
    if (p == BVPhaseStarting) { Set(@"phaseSince", [NSDate date]); Set(@"phaseBoot", [BVBootDetector sysctlString:"kern.bootsessionuuid"] ?: @""); Set(@"normalExit", @NO); }
    Sync();
}
+ (void)markOverlayStarted   { [self setPhase:BVPhaseStarting]; }
+ (void)markOverlayVisible   { [self setPhase:BVPhaseVisible]; }
+ (void)markOverlayFinishing { [self setPhase:BVPhaseFinishing]; }
+ (void)markOverlayFinished {
    Set(@"phase", kPhaseNames[BVPhaseCompleted]);
    Set(@"strikes", @0); Set(@"unknownCount", @0); Set(@"interrupts", nil); Set(@"normalExit", nil);
    Sync();
}
+ (void)markNormalTermination {
    BVPhase p = PhaseFromString(Get(@"phase"));
    if (p == BVPhaseStarting || p == BVPhaseVisible || p == BVPhaseFinishing) { Set(@"normalExit", @YES); Sync(); }
}
+ (void)markFatal:(NSString *)reason {
    Set(@"phase", kPhaseNames[BVPhaseIdle]);
    Set(@"autoDisabled", @YES);
    Set(@"autoDisabledReason", reason ?: @"internal error");
    Sync();
}
+ (void)resetFailsafe {
    for (NSString *k in @[@"phase", @"phaseSince", @"phaseBoot", @"normalExit", @"strikes", @"unknownCount", @"interrupts", @"autoDisabled", @"autoDisabledReason", @"launches", @"inFlight", @"inFlightSince"]) Set(k, nil);
    Sync();
}
+ (NSDictionary *)currentState {
    CFPreferencesAppSynchronize(Dom());
    return @{ @"autoDisabled": Get(@"autoDisabled") ?: @NO, @"strikes": Get(@"strikes") ?: @0, @"reason": Get(@"autoDisabledReason") ?: @"", @"phase": Get(@"phase") ?: @"idle" };
}
@end
