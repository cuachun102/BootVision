#import "BVSourceStream.h"
#import "BVActivityStreamSPI.h"
#import "BVStrings.h"
#import <dlfcn.h>
#import <stdatomic.h>
#import <mach/mach.h>
#import <mach/vm_map.h>

#define BV_STREAM_MAX_PER_SEC 60
#define BV_STREAM_MAX_BAD 3
#define BV_STREAM_MAX_BUFFER 65536

// ---- fault-tolerant memory access: a bad pointer yields NO instead of a SpringBoard crash -------------------------
static BOOL BVSafeCopy(const void *src, void *dst, size_t n) {
    if (!src || n == 0) return NO;
    vm_size_t out = 0;
    kern_return_t kr = vm_read_overwrite(mach_task_self(), (vm_address_t)src, n, (vm_address_t)dst, &out);
    return kr == KERN_SUCCESS && out == n;
}

// Reads a NUL-terminated string of at most `max` bytes without ever touching an unreadable page.
static NSString *BVSafeString(const char *p, size_t max) {
    if (!p) return nil;
    char buf[1025]; size_t got = 0;
    if (max > 1024) max = 1024;
    while (got < max) {
        size_t toPage = 4096 - (((uintptr_t)p + got) & 4095);
        size_t chunk = MIN(MIN(toPage, (size_t)128), max - got);
        if (!BVSafeCopy(p + got, buf + got, chunk)) return nil;
        char *nul = memchr(buf + got, 0, chunk);
        if (nul) { return [[NSString alloc] initWithBytes:buf length:(size_t)(nul - buf) encoding:NSUTF8StringEncoding]; }
        got += chunk;
    }
    return nil;   // unterminated within bound => treat as invalid
}

static BOOL BVRangeReadable(const void *p, size_t n) {
    if (n == 0) return YES;
    uint8_t b;
    return BVSafeCopy(p, &b, 1) && BVSafeCopy((const uint8_t *)p + n - 1, &b, 1);
}

@implementation BVSourceStream {
    BOOL _enabled;
    NSDate *_boot;
    bv_activity_stream_t _stream;
    bv_stream_cancel_t _cancel;
    BVLogEmitter _emit;
    atomic_bool _stopped;
    double _tokens; CFAbsoluteTime _lastRefill;
    atomic_ulong _suppressed;
    atomic_int _bad;
}
- (NSString *)name { return @"stream"; }
- (instancetype)initWithEnabled:(BOOL)enabled bootTime:(NSDate *)boot { if ((self = [super init])) { _enabled = enabled; _boot = boot; } return self; }

- (void)fail:(NSString *)why {
    BVLogEmitter e = _emit;
    if (e) e([BVLogEvent unavailableWithGroup:BVLogGroupStream message:BVLF(@"stream.unavailable", why)]);
}

// Returns the formatted text for an entry, or nil if ANY validation fails (caller counts failures and disables the source).
- (NSString *)validatedMessageFor:(bv_activity_stream_entry_t)entry formatter:(bv_log_copy_formatted_t)fmt
                          process:(NSString **)procOut pid:(pid_t *)pidOut date:(NSDate **)dateOut {
    // 1. copy the entry header + log_message into local storage (never dereference the remote struct directly)
    size_t need = offsetof(struct bv_activity_stream_entry_s, log_message) + sizeof(struct bv_log_message_s);
    uint8_t *local = alloca(need);
    if (!BVSafeCopy(entry, local, need)) return nil;
    struct bv_activity_stream_entry_s *le = (struct bv_activity_stream_entry_s *)local;

    // 2. scalar sanity: type, pid, timestamp window [boot-5min, now+10s], sizes
    if (le->type != BV_STREAM_TYPE_LOG_MESSAGE && le->type != BV_STREAM_TYPE_LEGACY_LOG_MESSAGE) return nil;
    if (le->pid <= 0 || le->pid > 99999) return nil;
    struct bv_log_message_s *m = &le->log_message;
    NSTimeInterval ts = m->tv_gmt.tv_sec + m->tv_gmt.tv_usec / 1e6;
    NSTimeInterval lo = (_boot ? _boot.timeIntervalSince1970 : 0) - 300, hi = [NSDate date].timeIntervalSince1970 + 10;
    if (m->tv_gmt.tv_usec < 0 || m->tv_gmt.tv_usec > 999999 || ts < lo || ts > hi) return nil;
    if (m->buffer_sz == 0 || m->buffer_sz > BV_STREAM_MAX_BUFFER || m->privdata_sz > BV_STREAM_MAX_BUFFER) return nil;

    // 3. pointer validity and buffer boundaries (first and last byte must be mapped)
    if (!m->buffer || !BVRangeReadable(m->buffer, m->buffer_sz)) return nil;
    if (m->privdata_sz && (!m->privdata || !BVRangeReadable(m->privdata, m->privdata_sz))) return nil;
    if (m->format && !BVSafeString(m->format, 1024)) return nil;
    if (m->subsystem && !BVSafeString(m->subsystem, 256)) return nil;
    if (m->category && !BVSafeString(m->category, 256)) return nil;
    NSString *img = le->proc_imagepath ? BVSafeString(le->proc_imagepath, 1024) : nil;
    if (le->proc_imagepath && !img) return nil;

    // 4. format with the system formatter, operating on OUR validated copy
    char *msg = fmt(m);
    if (!msg) return nil;
    NSString *text = [NSString stringWithUTF8String:msg] ?: @"";
    free(msg);
    *procOut = img.lastPathComponent ?: @"?"; *pidOut = le->pid; *dateOut = [NSDate dateWithTimeIntervalSince1970:ts];
    return text;
}

- (void)startWithEmitter:(BVLogEmitter)emit {
    _emit = [emit copy];
    if (!_enabled) {   // safe default: no private SPI is touched at all
        emit([BVLogEvent unavailableWithGroup:BVLogGroupStream message:BVL(@"stream.disabled")]);
        return;
    }
    atomic_store(&_stopped, false); atomic_store(&_suppressed, 0); atomic_store(&_bad, 0);
    _tokens = BV_STREAM_MAX_PER_SEC; _lastRefill = CFAbsoluteTimeGetCurrent();

    void *h = dlopen("/System/Library/PrivateFrameworks/LoggingSupport.framework/LoggingSupport", RTLD_LAZY);
    if (!h) { [self fail:BVL(@"stream.noentitle")]; return; }
    bv_stream_for_pid_t forPid = (bv_stream_for_pid_t)dlsym(h, "os_activity_stream_for_pid");
    bv_stream_resume_t resume = (bv_stream_resume_t)dlsym(h, "os_activity_stream_resume");
    _cancel = (bv_stream_cancel_t)dlsym(h, "os_activity_stream_cancel");
    bv_log_copy_formatted_t fmt = (bv_log_copy_formatted_t)dlsym(h, "os_log_copy_formatted_message");
    bv_stream_set_event_handler_t setEv = (bv_stream_set_event_handler_t)dlsym(h, "os_activity_stream_set_event_handler");
    if (!forPid || !resume || !_cancel || !fmt) { [self fail:BVL(@"stream.nosymbol")]; return; }

    __weak typeof(self) ws = self;
    pid_t me = getpid();
    uint32_t flags = BV_STREAM_HISTORICAL | BV_STREAM_NO_SENSITIVE;

    bv_stream_block_t block = ^bool(bv_activity_stream_entry_t entry, int error) {
        __strong typeof(ws) s = ws;
        if (!s || atomic_load(&s->_stopped)) return false;
        if (error != 0) {
            BVLogEmitter e = s->_emit;
            if (e) e([BVLogEvent unavailableWithGroup:BVLogGroupStream message:BVLF(@"stream.refused", error)]);
            atomic_store(&s->_stopped, true);
            return false;
        }
        if (!entry) return true;

        // rate limit BEFORE any work
        CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
        s->_tokens = MIN((double)BV_STREAM_MAX_PER_SEC, s->_tokens + (now - s->_lastRefill) * BV_STREAM_MAX_PER_SEC);
        s->_lastRefill = now;
        if (s->_tokens < 1.0) { atomic_fetch_add(&s->_suppressed, 1); return true; }
        s->_tokens -= 1.0;

        NSString *proc = nil; pid_t pid = 0; NSDate *when = nil;
        NSString *text = [s validatedMessageFor:entry formatter:fmt process:&proc pid:&pid date:&when];
        if (!text) {
            // non-log entry types are skipped silently inside validation only if type mismatched; count real layout failures
            uint32_t t = 0;
            if (BVSafeCopy(entry, &t, sizeof(t)) && (t == BV_STREAM_TYPE_LOG_MESSAGE || t == BV_STREAM_TYPE_LEGACY_LOG_MESSAGE)) {
                if (atomic_fetch_add(&s->_bad, 1) + 1 >= BV_STREAM_MAX_BAD) {
                    BVLogEmitter e = s->_emit;
                    if (e) e([BVLogEvent unavailableWithGroup:BVLogGroupStream message:BVLF(@"stream.unavailable", @"entry layout/validation mismatch - source disabled")]);
                    atomic_store(&s->_stopped, true);
                    return false;
                }
            }
            return true;
        }
        if (pid == me || !text.length || [text hasPrefix:BV_LOG_TAG]) return true;   // never feed back our own output
        BVLogGroup g = [proc isEqualToString:@"SpringBoard"] ? BVLogGroupSpringBoard : BVLogGroupStream;
        BVLogEmitter e = s->_emit;
        if (e) e([BVLogEvent eventWithGroup:g level:BVLogLevelInfo process:proc pid:pid date:when message:text]);
        unsigned long sup = atomic_exchange(&s->_suppressed, 0);
        if (sup && e) e([BVLogEvent internalWithMessage:BVLF(@"stream.suppressed", sup, BV_STREAM_MAX_PER_SEC)]);
        return true;
    };

    _stream = forPid(-1, flags, block);
    if (!_stream) { [self fail:BVL(@"stream.nosymbol")]; return; }
    if (setEv) setEv(_stream, ^(bv_activity_stream_t st, uint32_t event) {
        __strong typeof(ws) s = ws; if (!s) return;
        if (event == BV_STREAM_EVENT_FAILED) {
            BVLogEmitter e = s->_emit;
            if (e) e([BVLogEvent unavailableWithGroup:BVLogGroupStream message:BVLF(@"stream.refused", (int)event)]);
        }
    });
    resume(_stream);
    emit([BVLogEvent eventWithGroup:BVLogGroupStream level:BVLogLevelNotice process:@"BootVision" pid:me date:[NSDate date] message:BVL(@"stream.started")]);
}

- (void)stop {
    atomic_store(&_stopped, true);
    if (_stream && _cancel) { _cancel(_stream); }
    _stream = NULL; _emit = nil;
}
@end
