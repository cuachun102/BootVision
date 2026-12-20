#import "BVLogParser.h"

@implementation BVLogParser {
    NSDate *_boot, *_sbStart;
    BVLogGroup _groups;
    NSMutableSet<NSString *> *_seen;
    NSRegularExpression *_errRegex, *_okRegex, *_codeRegex;
}

- (instancetype)initWithBootTime:(NSDate *)bootTime springBoardStart:(NSDate *)sbStart enabledGroups:(BVLogGroup)groups {
    if ((self = [super init])) {
        _boot = bootTime; _sbStart = sbStart; _groups = groups;
        _seen = [NSMutableSet set];
        NSRegularExpressionOptions o = NSRegularExpressionCaseInsensitive;
        _errRegex  = [NSRegularExpression regularExpressionWithPattern:@"\\b(error|errors|failed|failure|fatal|panic|crash(ed)?|abort(ed)?|denied|invalid|timed out|exception)\\b" options:o error:nil];
        _okRegex   = [NSRegularExpression regularExpressionWithPattern:@"(\\bno errors?\\b|without error|error[ =:]+0\\b|errno[ =:]+0\\b|\\b0 errors?\\b|error[- ]?free)" options:o error:nil];
        _codeRegex = [NSRegularExpression regularExpressionWithPattern:@"(0x[0-9a-fA-F]{1,16}|\\b(?:error(?: code)?|errno|status|code)[ =:]+-?\\d+)" options:o error:nil];
    }
    return self;
}

- (BVLogEvent *)process:(BVLogEvent *)e {
    if (!e.message.length) return nil;
    NSRange all = NSMakeRange(0, e.message.length);

    // level: source-provided Error/Warning is authoritative; Info/Notice is refined by keywords
    if (e.level < BVLogLevelWarning && e.group != BVLogGroupInternal) {
        if ([_errRegex firstMatchInString:e.message options:0 range:all] &&
            ![_okRegex firstMatchInString:e.message options:0 range:all]) e.level = BVLogLevelError;
    }
    // errors bypass group filters, everything else obeys them
    if (e.level != BVLogLevelError && !(e.group & _groups)) return nil;

    // exact duplicate = same pid + same microsecond timestamp + same text. Undated lines are never deduplicated:
    // without a timestamp identical text may be a genuine repeat.
    if (e.dateKnown) {
        NSString *key = [NSString stringWithFormat:@"%d|%lld|%@", e.pid, (long long)(e.date.timeIntervalSince1970 * 1e6), e.message];
        if ([_seen containsObject:key]) return nil;
        if (_seen.count > 4000) [_seen removeAllObjects];
        [_seen addObject:key];
    }

    if (!e.dateKnown) {
        e.origin = BVLogOriginUndated; e.sinceBoot = -1;   // -1 = unknown, rendered as "?"
    } else {
        if (!e.originFixed) {
            e.origin = (_sbStart && [e.date compare:_sbStart] == NSOrderedAscending) ? BVLogOriginHistorical : BVLogOriginLive;
        }
        e.sinceBoot = _boot ? MAX(0, [e.date timeIntervalSinceDate:_boot]) : 0;
    }

    if (!e.code) {
        NSTextCheckingResult *m = [_codeRegex firstMatchInString:e.message options:0 range:all];
        if (m) e.code = [e.message substringWithRange:m.range];
    }
    return e;
}
@end
