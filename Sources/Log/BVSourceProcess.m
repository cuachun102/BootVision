#import "BVSourceProcess.h"
#import "BVStrings.h"
#import <sys/sysctl.h>

// libproc.h is not in the iOS SDK, but the symbol is exported by libSystem.
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);

typedef NS_ENUM(NSInteger, BVProcClass) { BVProcClassUnknown, BVProcClassDaemon, BVProcClassApp, BVProcClassService };

// Classification uses the executable PATH (real metadata), not the process name. No path => unknown.
static BVProcClass BVClassify(pid_t pid) {
    char path[4096];
    if (proc_pidpath(pid, path, sizeof(path)) <= 0) return BVProcClassUnknown;
    if (strstr(path, "/usr/libexec/") || strstr(path, "/usr/sbin/") || strncmp(path, "/sbin/", 6) == 0 ||
        strstr(path, "/basebin/")) return BVProcClassDaemon;
    if (strstr(path, "/XPCServices/")) return BVProcClassService;
    if (strstr(path, ".app/")) return BVProcClassApp;
    return BVProcClassUnknown;
}

@implementation BVSourceProcess {
    dispatch_queue_t _q;
    dispatch_source_t _timer;
    NSMutableDictionary<NSNumber *, NSString *> *_known;   // pid -> "name|startSec.usec"
    NSMutableDictionary<NSNumber *, NSString *> *_names;
    BVLogEmitter _emit;
    NSDate *_boot;
    BOOL _baseline;
}
- (NSString *)name { return @"process"; }
- (instancetype)initWithBootTime:(NSDate *)boot { if ((self = [super init])) _boot = boot; return self; }

- (BOOL)scan:(NSMutableArray<BVLogEvent *> *)out failed:(int *)err {
    int mib[3] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL };
    size_t len = 0;
    if (sysctl(mib, 3, NULL, &len, NULL, 0) != 0) { *err = errno; return NO; }
    len += len / 8;
    struct kinfo_proc *procs = malloc(len);
    if (!procs) { *err = ENOMEM; return NO; }
    if (sysctl(mib, 3, procs, &len, NULL, 0) != 0) { *err = errno; free(procs); return NO; }
    size_t n = len / sizeof(struct kinfo_proc);
    NSMutableSet *alive = [NSMutableSet set];
    for (size_t i = 0; i < n; i++) {
        pid_t pid = procs[i].kp_proc.p_pid;
        if (pid <= 0) continue;
        char comm[MAXCOMLEN + 1]; strlcpy(comm, procs[i].kp_proc.p_comm, sizeof(comm));
        NSString *name = [NSString stringWithUTF8String:comm] ?: @"?";
        struct timeval st = procs[i].kp_proc.p_un.__p_starttime;
        NSString *sig = [NSString stringWithFormat:@"%@|%ld.%06d", name, (long)st.tv_sec, (int)st.tv_usec];
        [alive addObject:@(pid)];
        if ([_known[@(pid)] isEqualToString:sig]) continue;
        _known[@(pid)] = sig; _names[@(pid)] = name;

        BVProcClass cls = BVClassify(pid);
        BVLogGroup g = cls == BVProcClassDaemon ? BVLogGroupDaemon : BVLogGroupProcess;
        NSString *clsText = cls == BVProcClassDaemon ? BVL(@"proc.class.daemon") : cls == BVProcClassUnknown ? BVL(@"proc.class.unknown") : @"";
        BOOL haveStart = st.tv_sec > 0;
        NSDate *when = haveStart ? [NSDate dateWithTimeIntervalSince1970:st.tv_sec + st.tv_usec / 1e6] : nil;
        NSString *msg;
        if (_baseline) {
            NSString *since = (haveStart && _boot) ? [NSString stringWithFormat:@"%.3f", MAX(0, [when timeIntervalSinceDate:_boot])] : @"?";
            msg = BVLF(@"proc.baseline", since, name, clsText);
        } else {
            msg = [BVLF(@"proc.start", name) stringByAppendingString:clsText];
        }
        // Baseline entries keep the process' real start time; if the kernel gave none the event is undated, never "now".
        BVLogEvent *e = when ? [BVLogEvent eventWithGroup:g level:BVLogLevelInfo process:name pid:pid date:(_baseline ? when : [NSDate date]) message:msg]
                             : [BVLogEvent undatedEventWithGroup:g level:BVLogLevelInfo process:name pid:pid message:msg];
        [out addObject:e];
    }
    if (!_baseline) {   // exits only make sense after the baseline
        for (NSNumber *pid in [_known.allKeys copy]) {
            if ([alive containsObject:pid]) continue;
            NSString *nm = _names[pid] ?: @"?";
            [out addObject:[BVLogEvent eventWithGroup:BVLogGroupProcess level:BVLogLevelInfo process:nm pid:pid.intValue date:[NSDate date] message:BVLF(@"proc.exit", nm)]];
            [_known removeObjectForKey:pid]; [_names removeObjectForKey:pid];
        }
    }
    free(procs);
    return YES;
}

- (void)tick {
    BVLogEmitter emit = _emit; if (!emit) return;
    NSMutableArray *evs = [NSMutableArray array]; int err = 0;
    if ([self scan:evs failed:&err]) {
        if (_baseline) [evs sortUsingComparator:^NSComparisonResult(BVLogEvent *a, BVLogEvent *b) {
            if (!a.date || !b.date) return NSOrderedSame;
            return [a.date compare:b.date]; }];
        for (BVLogEvent *e in evs) emit(e);
        _baseline = NO;
    } else {
        emit([BVLogEvent unavailableWithGroup:BVLogGroupProcess message:BVLF(@"proc.unavailable", err, strerror(err))]);
        [self stop];   // a refused source is not retried
    }
}

- (void)startWithEmitter:(BVLogEmitter)emit {
    _emit = [emit copy]; _baseline = YES;
    _known = [NSMutableDictionary dictionary]; _names = [NSMutableDictionary dictionary];
    _q = dispatch_queue_create("com.bootvision.process", DISPATCH_QUEUE_SERIAL);
    dispatch_async(_q, ^{ [self tick]; });
    _timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, _q);
    dispatch_source_set_timer(_timer, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), 2 * NSEC_PER_SEC, 500 * NSEC_PER_MSEC);   // 0.5 Hz
    dispatch_source_set_event_handler(_timer, ^{ [self tick]; });
    dispatch_resume(_timer);
}

- (void)stop {
    if (_timer) { dispatch_source_cancel(_timer); _timer = nil; }
    _emit = nil;
}
@end
