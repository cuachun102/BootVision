# BootVision (Dopamine RootHide · iOS 18.5 · iPhone 11 / arm64e)

Overlay khởi động tùy biến hiển thị **dữ liệu log thật** sau Respring hoặc sau khi jailbreak được kích hoạt lại.
Hai giao diện: **Apple Boot** (logo Apple + verbose log) và **Custom Boot** (logo ảnh/văn bản, di chuyển lên, log bên dưới).

> **Trạng thái trung thực:** source đã biên dịch và link thành công (Theos roothide, SDK iPhoneOS 16.5), nhưng **chưa chạy trên thiết bị** và **chưa có file .deb nạp được trên iOS 18.5**.
> Lý do: iOS 15+ yêu cầu arm64e ABI mới, chỉ Xcode/macOS tạo được. Xem mục 3.

## 1. Kiến trúc

```
SpringBoard (inject qua ElleKit)
 ├─ %ctor ──► BVController.bootstrapEarly
 │             ├─ BVPreferences.load        (đọc 1 lần; đổi cài đặt áp dụng từ lần Respring sau)
 │             ├─ BVSafetyManager           (cổng fail-safe, TRƯỚC mọi UI/collector)
 │             ├─ BVBootDetector            (Respring hay Reboot: so kern.bootsessionuuid)
 │             └─ BVLogCollector.start      (khởi động các nguồn log)
 └─ -[SpringBoard applicationDidFinishLaunching:] (%orig chạy trước, không làm chậm)
               └─► BVController.presentIfReady → BVBootRenderer + vòng tick 80 ms
```

| Module | Việc làm |
|---|---|
| BVBootDetector | sysctl `kern.boottime`, `kern.bootsessionuuid`, `kern.version`, giờ khởi chạy SpringBoard; phân loại Respring/Reboot; phát hiện ElleKit qua dyld; `jbroot()` |
| BVLogCollector | Giữ các nguồn, hàng đợi an toàn luồng, lô đầu tiên (≤0,5 s) được sắp theo thời gian thật |
| Nguồn log | `System` (một lần), `Process` (sysctl KERN_PROC_ALL, giờ start thật của kernel, poll 1,5 s), `Images` (dyld), `Kernel` (probe `kern.msgbuf`), `SpringBoard` (Darwin + UIKit notification), `Stream` (os_activity_stream, live + history buffer) |
| BVLogParser | Phân loại lỗi (từ khóa, trừ "no error"), trích mã lỗi, lọc nhóm tắt (lỗi luôn hiện), bỏ trùng tuyệt đối, gắn nhãn HIST/LIVE theo giờ SpringBoard start |
| BVBootRenderer / BVLogView / BVBootAnimation / BVProgressBar | Cửa sổ overlay (không nhận chạm, không thành key window), 2 theme, animation, log tự cuộn |
| BVSafetyManager | Fail-safe (mục 5) |
| BootVisionPrefs | Preference bundle (PSListController), EN/VI, chọn ảnh bằng PHPicker |

Nhãn log: `[+giây_từ_boot] HIST|LIVE|N/A|BV tiến_trình(pid): nội_dung`
- **HIST**: sự kiện có thời điểm trước khi SpringBoard khởi chạy. **LIVE**: sau đó. **N/A**: nguồn đã thử nhưng hệ thống từ chối (kèm errno/mã). **BV**: trạng thái nội bộ (giới hạn tốc độ, khôi phục cấu hình).
- Không có dòng nào được tạo ra để "trông giống" boot. Không có độ trễ giả.

## 2. Cấu trúc thư mục

```
BootVision/
├─ Makefile  control  BootVision.plist (filter com.apple.springboard)
├─ Tweak/Tweak.x
├─ Sources/{Core,Detector,Log,UI,Safety}/*.{h,m}
├─ BootVisionPrefs/ (Makefile, BVRootListController, Resources/{Info,Root}.plist, en|vi.lproj)
├─ layout/Library/PreferenceLoader/Preferences/BootVision.plist
├─ tools/gen_prefs.py          (sinh Root.plist + strings EN/VI từ một bảng)
├─ scripts/{build-macos.sh,validate-package.py,check-config.py}
├─ docs/{CHANGELOG.md,VERIFICATION.md,TESTING.md}
└─ .github/workflows/build.yml (build macOS + validate-package.py, fail khi bất kỳ kiểm tra nào lỗi)
```

## 3. Build (bắt buộc macOS/Xcode để ra arm64e ABI mới)

**Cách A – GitHub Actions (không cần Mac):** đẩy thư mục này lên một repo GitHub → tab *Actions* → *Build BootVision* → *Run workflow* → tải artifact `BootVision-deb`. Workflow chạy `scripts/validate-package.py` và **fail** nếu ABI cũ, thiếu tài nguyên, sai control, v.v.

**Cách B – Mac:** cài Xcode, `brew install ldid dpkg make xz`, rồi `./scripts/build-macos.sh` (script cũng dừng nếu validator lỗi) → `packages/com.bootvision.tweak_1.0.0_iphoneos-arm64e.deb`.

**Vì sao không build trên Linux:** đã thử toolchain Linux (clang 11 và Apple-clang 13): `cpusubtype = 0x2` (ABI cũ), iOS 15+ yêu cầu `0x80000002`. theos.dev ghi rõ ld64 cần thiết chỉ có trong Xcode. Công cụ chuyển đổi allemande đã thử nhưng không đổi header và in giá trị bất thường, nên **không dùng** cho tweak chạm SpringBoard.

## 4. Cài đặt / gỡ / khôi phục

**Cài:** mở file .deb bằng Sileo/Zebra (hoặc `dpkg -i`), rồi Respring. Cần `preferenceloader` và `mobilesubstrate` (ElleKit cung cấp). Tên gói phụ thuộc chưa được xác minh trên repo RootHide — nếu apt báo thiếu, cài preferenceloader từ repo của bạn.

**Settings:** mục BootVision phải xuất hiện trong Settings. Nếu không, bật tweak injection cho Settings trong RootHide Manager (chưa xác minh trên Dopamine RootHide 3).

**Gỡ:** gỡ gói trong Sileo/Zebra → Respring. Dữ liệu cài đặt nằm ở `com.bootvision.tweak.plist` và `com.bootvision.state.plist` trong `/var/mobile/Library/Preferences/` (tự xóa nếu muốn).

**Khi lỗi (theo mức độ):**
1. Overlay tự tắt sau lỗi: Settings → BootVision → *Reset fail-safe…* (chỉ xóa trạng thái an toàn, có xác nhận). *Reset settings to defaults…* là nút riêng, **không** xóa trạng thái an toàn.
2. Tắt khẩn cấp không cần UI: tạo file rỗng `<jbroot>/var/mobile/Library/BootVision/DISABLE` (SSH/Filza) → Respring.
3. SpringBoard crash lặp: dùng Safe Mode của Dopamine, rồi gỡ gói.
4. Đặt `enabled = false` trong `com.bootvision.tweak.plist`.

## 5. Fail-safe (SafetyManager)
- Vòng đời lưu đĩa (đồng bộ): `starting → visible → finishing → completed`, kèm `phaseSince`, boot session và cờ `normalExit`.
- Lần khởi chạy sau thấy vòng đời dang dở thì phân loại theo thứ tự: bản ghi hỏng ⇒ xóa; đã reboot (boot session khác) ⇒ xóa; có `UIApplicationWillTerminate` ⇒ thoát bình thường, không phạt; còn lại tìm báo cáo crash `SpringBoard*.ips/.crash` trong `/var/mobile/Library/Logs/CrashReporter` mới hơn thời điểm bắt đầu: **có** ⇒ crash thật (strike, bỏ qua 1 lần, đủ ngưỡng ⇒ tự vô hiệu); **không có** ⇒ bị ngắt thông thường (không strike, nhưng ≥3 lần trong 10 phút thì coi là không rõ); **không đọc được thư mục** ⇒ không rõ (đếm riêng, tự vô hiệu ở ngưỡng+2).
- Overlay kết thúc sạch ⇒ xóa strike. Tự vô hiệu kéo dài đến khi người dùng Reset fail-safe.
- ≥3 lần SpringBoard khởi chạy trong 60 s ⇒ không hiện overlay (không phạt).
- Mọi điểm vào bọc `@try/@catch`; lỗi ⇒ gỡ cửa sổ, dừng nguồn log, tự vô hiệu.
- Nguyên tắc: không chắc chắn ⇒ không hiện overlay. Việc đọc báo cáo crash là heuristic, chưa kiểm chứng trên thiết bị (SpringBoard có thể không đọc được thư mục đó).

## 6. Hoàn tất tự động
Overlay đóng khi **đồng thời**: đủ thời gian tối thiểu **và** SpringBoard báo khởi động xong (Darwin `finishedstartup`/`lockstate`) **và** animation xong **và** log im ≥1 s. Thu thập log chỉ dừng lúc này. Giới hạn trần (mặc định 45 s) luôn đóng overlay. Không có nút nào, chạm xuyên qua. Thanh tiến trình luôn là **indeterminate**.

## 7. Báo cáo kiểm thử (trung thực)

| Hạng mục | Kết quả |
|---|---|
| Biên dịch tweak + prefs, arm64e, Theos roothide, SDK 16.5, clang Linux | **Đạt** (không lỗi; chỉ cảnh báo ABI đã biết) |
| Link + ký ldid | **Đạt** |
| `check-config.py`: khóa Root.plist đều được tweak đọc; nhãn EN/VI đầy đủ; có đủ điều khiển mới | **Đạt** |
| `validate-package.py` trên .deb build từ Linux | 98 kiểm tra đạt, **2 FAIL đúng dự kiến** (ABI cũ `0x2`) |
| `validate-package.py` bắt lỗi thiếu icon / sai Architecture (thử âm tính) | **Đạt** |
| Test 1–6 (cài đặt, injection, Apple/Custom Boot, log engine, ổn định, Full Reboot) | **CHƯA THỰC HIỆN** — cần thiết bị |
| .deb nạp được trên iOS 18.5 / Dopamine RootHide | **CHƯA CÓ** — cần build macOS và test máy thật |

Chi tiết từng lỗi: `docs/VERIFICATION.md`; thay đổi: `docs/CHANGELOG.md`.

## 8. Giới hạn kỹ thuật còn tồn tại
1. **Chưa xác minh trên máy thật:** toàn bộ hành vi runtime. Không có tuyên bố nào về việc chạy được trên iOS 18.5 hay Dopamine RootHide.
2. **Historical log:** chỉ có dữ kiện kernel (boot time, version, process start time). `kern.msgbuf` thường bị từ chối ⇒ dòng N/A. Dòng không có mốc thời gian riêng được hiển thị là `[+ ?]` / `????`, không bao giờ gán giờ hiện tại.
3. **Live stream (`os_activity_stream`) là SPI riêng tư, MẶC ĐỊNH TẮT** (bật trong Settings → Experimental). Layout struct lấy từ header lldb, chưa kiểm chứng trên 18.5; có kiểm tra kích thước/offset lúc biên dịch (chỉ chứng minh khớp khai báo, không chứng minh khớp thiết bị), kiểm tra con trỏ bằng `vm_read_overwrite`, tự tắt sau 3 lần dữ liệu sai. Có thể thiếu entitlement ⇒ N/A.
4. Giới hạn 60 sự kiện/giây cho stream, hàng đợi 5000; số sự kiện bị bỏ được báo trên màn hình.
5. Phân loại tiến trình dựa trên đường dẫn thực thi (`proc_pidpath`); không xác định được ⇒ ghi `[class unknown]`. Lần quét đầu là baseline, không tạo sự kiện "mới khởi động" giả.
6. Cửa sổ overlay: mặc định level `UIWindowLevelAlert+1`, **không** dùng `_setSecure:`; level 1e7 và secure là tùy chọn nâng cao, chưa kiểm chứng. Overlay không nhận chạm và không là key window.
7. Full reboot: chỉ hiện sau khi Dopamine kích hoạt và SpringBoard được inject. Userspace reboot giữ boot session ⇒ phân loại là Respring.
8. Tín hiệu Darwin `finishedstartup`/`lockstate` chưa kiểm chứng; nếu không có, overlay đóng bằng giới hạn trần.
9. Logo Apple dùng glyph U+F8FF của font hệ thống.
10. Tên gói phụ thuộc (`preferenceloader`, `mobilesubstrate`) và việc Settings nạp bundle trên RootHide chưa xác minh. Icon Settings chưa xem trên máy.
11. Không có .deb trong gói này: cần macOS (Xcode ld64) để ra arm64e ABI mới.
