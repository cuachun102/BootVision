// BVActivityStreamSPI.h - private LoggingSupport SPI used by `log`, lldb DarwinLog and Antoine.
// Struct layout follows LLVM lldb's ActivityStreamSPI.h (Apache-2.0 WITH LLVM-exception):
//   tools/debugserver/source/MacOSX/DarwinLog/ActivityStreamSPI.h
// STATUS: NOT verified against iOS 18.5. The compile-time asserts below only prove that THIS declaration matches the
// LP64 layout derived from the lldb header; they cannot prove the device uses that layout. BVSourceStream therefore
// ships disabled by default and validates every entry with fault-tolerant memory reads before using it.
#import <Foundation/Foundation.h>
#import <sys/time.h>

#define OS_ACTIVITY_MAX_CALLSTACK 32

enum {
    BV_STREAM_PROCESS_ONLY = 0x01, BV_STREAM_SKIP_DECODE = 0x02, BV_STREAM_PAYLOAD = 0x04,
    BV_STREAM_HISTORICAL = 0x08, BV_STREAM_CALLSTACK = 0x10, BV_STREAM_DEBUG = 0x20,
    BV_STREAM_BUFFERED = 0x40, BV_STREAM_NO_SENSITIVE = 0x80, BV_STREAM_INFO = 0x100
};
enum { BV_STREAM_TYPE_LOG_MESSAGE = 0x0400, BV_STREAM_TYPE_LEGACY_LOG_MESSAGE = 0x0480 };
enum { BV_STREAM_EVENT_STARTED = 1, BV_STREAM_EVENT_STOPPED = 2, BV_STREAM_EVENT_FAILED = 3, BV_STREAM_EVENT_CHUNK_STARTED = 4, BV_STREAM_EVENT_CHUNK_FINISHED = 5 };

typedef uint64_t bv_activity_id_t;
typedef struct bv_activity_stream_s *bv_activity_stream_t;
typedef struct bv_activity_stream_entry_s *bv_activity_stream_entry_t;

#define BV_STREAM_COMMON() \
    uint64_t trace_id; uint64_t timestamp; uint64_t thread; \
    const uint8_t *image_uuid; const char *image_path; \
    struct timeval tv_gmt; struct timezone tz; uint32_t offset

typedef struct bv_stream_common_s { BV_STREAM_COMMON(); } bv_stream_common_s;
struct bv_activity_create_s { BV_STREAM_COMMON(); const char *name; bv_activity_id_t creator_aid; uint64_t unique_pid; };
struct bv_activity_transition_s { BV_STREAM_COMMON(); bv_activity_id_t transition_id; };
typedef struct bv_log_message_s {
    BV_STREAM_COMMON();
    const char *format; const uint8_t *buffer; size_t buffer_sz;
    const uint8_t *privdata; size_t privdata_sz;
    const char *subsystem; const char *category;
    uint32_t oversize_id; uint8_t ttl; bool persisted;
} *bv_log_message_t;
struct bv_trace_message_v2_s { BV_STREAM_COMMON(); const char *format; const void *buffer; size_t bufferLen; void *payload; };
struct bv_useraction_s { BV_STREAM_COMMON(); const char *action; bool persisted; };
struct bv_signpost_s {
    BV_STREAM_COMMON(); const char *format; const uint8_t *buffer; size_t buffer_sz; const uint8_t *privdata; size_t privdata_sz;
    const char *subsystem; const char *category; uint64_t duration_nsec; uint32_t callstack_depth; uint64_t callstack[OS_ACTIVITY_MAX_CALLSTACK];
};
struct bv_statedump_s { BV_STREAM_COMMON(); char *message; size_t message_size; char image_path_buffer[1024]; };

struct bv_activity_stream_entry_s {
    uint32_t type;
    pid_t pid;
    uint64_t proc_id;
    const uint8_t *proc_imageuuid;
    const char *proc_imagepath;
    bv_activity_id_t activity_id;
    bv_activity_id_t parent_id;
    union {
        bv_stream_common_s common;
        struct bv_activity_create_s activity_create;
        struct bv_activity_transition_s activity_transition;
        struct bv_log_message_s log_message;
        struct bv_trace_message_v2_s trace_message;
        struct bv_useraction_s useraction;
        struct bv_signpost_s signpost;
        struct bv_statedump_s statedump;
    };
};

typedef bool (^bv_stream_block_t)(bv_activity_stream_entry_t entry, int error);
typedef void (^bv_stream_event_block_t)(bv_activity_stream_t stream, uint32_t event);

typedef bv_activity_stream_t (*bv_stream_for_pid_t)(pid_t pid, uint32_t flags, bv_stream_block_t block);
typedef void (*bv_stream_resume_t)(bv_activity_stream_t s);
typedef void (*bv_stream_cancel_t)(bv_activity_stream_t s);
typedef char *(*bv_log_copy_formatted_t)(bv_log_message_t msg);
typedef void (*bv_stream_set_event_handler_t)(bv_activity_stream_t s, bv_stream_event_block_t block);

// ---- Compile-time layout assertions (LP64, arm64/arm64e) -------------------------------------------------------
// Expected offsets derived by hand from the lldb header's field order and natural alignment.
#include <stddef.h>
_Static_assert(sizeof(struct timeval) == 16, "timeval size");
_Static_assert(sizeof(struct timezone) == 8, "timezone size");
_Static_assert(sizeof(bv_stream_common_s) == 72, "common block size");
_Static_assert(offsetof(bv_stream_common_s, trace_id) == 0, "trace_id");
_Static_assert(offsetof(bv_stream_common_s, image_path) == 32, "image_path");
_Static_assert(offsetof(bv_stream_common_s, tv_gmt) == 40, "tv_gmt");
_Static_assert(offsetof(bv_stream_common_s, tz) == 56, "tz");
_Static_assert(offsetof(bv_stream_common_s, offset) == 64, "offset");
_Static_assert(offsetof(struct bv_log_message_s, format) == 72, "format");
_Static_assert(offsetof(struct bv_log_message_s, buffer) == 80, "buffer");
_Static_assert(offsetof(struct bv_log_message_s, buffer_sz) == 88, "buffer_sz");
_Static_assert(offsetof(struct bv_log_message_s, privdata) == 96, "privdata");
_Static_assert(offsetof(struct bv_log_message_s, privdata_sz) == 104, "privdata_sz");
_Static_assert(offsetof(struct bv_log_message_s, subsystem) == 112, "subsystem");
_Static_assert(offsetof(struct bv_log_message_s, category) == 120, "category");
_Static_assert(offsetof(struct bv_log_message_s, oversize_id) == 128, "oversize_id");
_Static_assert(sizeof(struct bv_log_message_s) == 136, "log_message size");
_Static_assert(offsetof(struct bv_activity_stream_entry_s, pid) == 4, "entry.pid");
_Static_assert(offsetof(struct bv_activity_stream_entry_s, proc_imagepath) == 24, "entry.proc_imagepath");
_Static_assert(offsetof(struct bv_activity_stream_entry_s, log_message) == 48, "entry.log_message");
