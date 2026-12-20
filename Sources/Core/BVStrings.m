#import "BVStrings.h"

static NSString *gLang = @"en";

void BVSetLanguage(NSString *lang) { gLang = [lang isEqualToString:@"vi"] ? @"vi" : @"en"; }

static NSDictionary<NSString *, NSArray<NSString *> *> *BVTable(void) {
    static NSDictionary *t;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        t = @{
            // key : @[ English, Vietnamese ]
            @"sys.ios":            @[@"iOS %@ (build %@)", @"iOS %@ (bản dựng %@)"],
            @"sys.kernel":         @[@"Kernel: %@", @"Kernel: %@"],
            @"sys.device":         @[@"Device: %@", @"Thiết bị: %@"],
            @"sys.boottime":       @[@"System boot time (kern.boottime) | session %@", @"Thời điểm khởi động hệ thống (kern.boottime) | phiên %@"],
            @"sys.sbstart":        @[@"SpringBoard started, pid %d", @"SpringBoard đã khởi chạy, pid %d"],
            @"sys.bootkind.respring": @[@"Detected: SpringBoard restart (same boot session)", @"Phát hiện: khởi động lại SpringBoard (cùng phiên boot)"],
            @"sys.bootkind.reboot":   @[@"Detected: full reboot (new boot session), jailbreak is active", @"Phát hiện: khởi động lại thiết bị (phiên boot mới), jailbreak đang hoạt động"],
            @"sys.bootkind.unknown":  @[@"Boot kind unknown (first run after install)", @"Chưa xác định loại khởi động (lần chạy đầu sau khi cài)"],
            @"sys.jbroot":         @[@"Jailbreak root resolved: %@", @"Đã xác định jailbreak root: %@"],
            @"sys.jbroot.none":    @[@"Jailbreak root: not resolved", @"Jailbreak root: không xác định được"],
            @"sys.ellekit.yes":    @[@"ElleKit/substrate image present in SpringBoard", @"Có ElleKit/substrate trong SpringBoard"],
            @"sys.ellekit.no":     @[@"ElleKit image not found by name in SpringBoard", @"Không thấy image ElleKit theo tên trong SpringBoard"],
            @"sys.bootvision":     @[@"BootVision %@ injected into SpringBoard", @"BootVision %@ đã được inject vào SpringBoard"],
            @"cfg.recovered":      @[@"Config: %lu invalid value(s) replaced by defaults (stored data untouched)", @"Cấu hình: %lu giá trị không hợp lệ đã dùng mặc định (dữ liệu đã lưu không bị sửa)"],
            @"proc.baseline":      @[@"already running at BootVision start (started +%@s): %@%@", @"đã chạy sẵn khi BootVision bắt đầu (khởi chạy +%@s): %@%@"],
            @"proc.class.unknown": @[@" [class unknown]", @" [chưa phân loại]"],
            @"proc.class.daemon":  @[@" [daemon]", @" [daemon]"],
            @"proc.start":         @[@"process started: %@", @"tiến trình khởi chạy: %@"],
            @"proc.exit":         @[@"process exited: %@", @"tiến trình đã thoát: %@"],
            @"proc.unavailable":   @[@"process list not accessible (sysctl errno %d: %s)", @"không đọc được danh sách tiến trình (sysctl errno %d: %s)"],
            @"img.loaded":         @[@"tweak/jailbreak image loaded: %@", @"image tweak/jailbreak đã nạp: %@"],
            @"img.summary":        @[@"SpringBoard images: %u total, %u from jailbreak paths", @"Image trong SpringBoard: %u tổng, %u từ đường dẫn jailbreak"],
            @"kernel.line.undated": @[@"%@", @"%@"],
            @"kernel.note":        @[@"kernel buffer lines carry no recoverable timestamp unless the line has its own", @"dòng kernel buffer không có mốc thời gian khôi phục được, trừ khi dòng tự có"],
            @"collector.dropped":  @[@"%lu event(s) dropped: ingest queue full (cap %d)", @"%lu sự kiện bị bỏ: hàng đợi đầy (giới hạn %d)"],
            @"stream.disabled":    @[@"live system log stream disabled: experimental, private ABI not verified (enable in Settings > Advanced)", @"luồng system log trực tiếp đang tắt: thử nghiệm, ABI riêng tư chưa xác minh (bật trong Cài đặt > Nâng cao)"],
            @"kernel.unavailable": @[@"kernel ring buffer not accessible (%s, errno %d)", @"không đọc được kernel ring buffer (%s, errno %d)"],
            @"stream.unavailable": @[@"live system log stream unavailable: %@", @"luồng system log trực tiếp không khả dụng: %@"],
            @"stream.noentitle":   @[@"LoggingSupport.framework could not be loaded", @"Không nạp được LoggingSupport.framework"],
            @"stream.nosymbol":    @[@"os_activity_stream_* symbols not found", @"Không tìm thấy các symbol os_activity_stream_*"],
            @"stream.refused":     @[@"stream refused or failed (code %d) - missing logging entitlement for SpringBoard?", @"stream bị từ chối/lỗi (mã %d) - SpringBoard có thể thiếu entitlement logging?"],
            @"stream.started":     @[@"live system log stream started", @"đã bắt đầu luồng system log trực tiếp"],
            @"stream.suppressed":  @[@"%lu stream event(s) not displayed (rate limit %d/s)", @"%lu sự kiện stream không hiển thị (giới hạn %d/giây)"],
            @"stream.collapsed":   @[@"%lu earlier event(s) collapsed in view", @"%lu sự kiện trước đó đã được gộp trong khung hiển thị"],
            @"sb.event.finished":  @[@"SpringBoard reports startup finished", @"SpringBoard báo đã khởi động xong"],
            @"sb.event.lockstate": @[@"lock state changed (state=%llu)", @"trạng thái khóa thay đổi (state=%llu)"],
            @"sb.event.blank":     @[@"screen blank state changed (state=%llu)", @"trạng thái tắt màn hình thay đổi (state=%llu)"],
            @"sb.event.launched":  @[@"UIApplication: did finish launching", @"UIApplication: đã hoàn tất khởi chạy"],
            @"sb.event.active":    @[@"UIApplication: became active", @"UIApplication: đã active"],
            @"sb.event.protected": @[@"protected data available", @"dữ liệu được bảo vệ đã khả dụng"],
            @"end.ready":          @[@"startup complete - closing overlay", @"khởi động hoàn tất - đóng giao diện"],
            @"end.timeout":        @[@"completion not signalled within %.0fs - closing overlay (safety cap)", @"không nhận được tín hiệu hoàn tất sau %.0fs - đóng giao diện (giới hạn an toàn)"],
            @"tag.hist":           @[@"HIST", @"HIST"],
            @"tag.live":           @[@"LIVE", @"LIVE"],
            @"tag.na":             @[@"N/A ", @"N/A "],
            @"tag.undated":        @[@"????", @"????"],
            @"tag.bv":             @[@"BV  ", @"BV  "],
        };
    });
    return t;
}

NSString *BVL(NSString *key) {
    NSArray *e = BVTable()[key];
    if (!e) return key;
    return e[[gLang isEqualToString:@"vi"] ? 1 : 0];
}

NSString *BVLF(NSString *key, ...) {
    NSString *fmt = BVL(key);
    va_list args;
    va_start(args, key);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    return s;
}
