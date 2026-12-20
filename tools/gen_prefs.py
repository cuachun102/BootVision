#!/usr/bin/env python3
"""Generates BootVisionPrefs/Resources/Root.plist and en/vi Localizable strings from one table."""
import plistlib, os
D = "com.bootvision.tweak"
OUT = os.path.join(os.path.dirname(__file__), "..", "BootVisionPrefs", "Resources")
VI = {}
items = []
def vi(en, v): VI[en] = v
def group(label, vi_label, footer=None, vi_footer=None):
    d = {"cell": "PSGroupCell", "label": label}; vi(label, vi_label)
    if footer: d["footerText"] = footer; vi(footer, vi_footer)
    items.append(d)
def switch(key, label, vi_label, default):
    vi(label, vi_label)
    items.append({"cell": "PSSwitchCell", "label": label, "key": key, "default": default, "defaults": D})
def slider(key, label, vi_label, default, lo, hi):
    vi(label, vi_label)
    items.append({"cell": "PSGroupCell", "label": label})
    items.append({"cell": "PSSliderCell", "key": key, "default": default, "min": lo, "max": hi, "showValue": True, "defaults": D, "isSegmented": False})
def choice(key, label, vi_label, default, opts):
    vi(label, vi_label)
    for en, v, vv in opts: vi(en, v)
    items.append({"cell": "PSLinkListCell", "label": label, "key": key, "default": default, "defaults": D,
                  "detail": "PSListItemsController", "validValues": [o[2] for o in opts],
                  "validTitles": [o[0] for o in opts], "shortTitles": [o[0] for o in opts]})
def text(key, label, vi_label, default, caps=False):
    vi(label, vi_label)
    items.append({"cell": "PSEditTextCell", "label": label, "key": key, "default": default, "defaults": D,
                  "autoCapitalization": "None", "autoCorrection": "No", "noAutoCorrect": True})
def button(action, label, vi_label):
    vi(label, vi_label)
    items.append({"cell": "PSButtonCell", "label": label, "action": action})

# ---------------- General ----------------
group("General", "Chung", "Changes apply from the next respring.", "Thay đổi chỉ áp dụng từ lần Respring tiếp theo.")
switch("enabled", "Enable BootVision", "Bật BootVision", True)
choice("theme", "Theme", "Giao diện", 0, [("Apple Boot", "Apple Boot", 0), ("Custom Boot", "Custom Boot", 1)])
switch("triggerOnRespring", "Show after Respring", "Hiện sau Respring", True)
switch("triggerOnReboot", "Show after reboot (jailbreak active)", "Hiện sau khi khởi động lại (đã jailbreak)", True)
switch("showProgress", "Progress bar (indeterminate)", "Thanh tiến trình (không xác định)", True)
slider("minDuration", "Minimum display time (s)", "Thời gian hiển thị tối thiểu (giây)", 3.0, 1.0, 30.0)
# ---------------- Logo ----------------
group("Logo (Custom Boot)", "Logo (Custom Boot)", "Image is converted to PNG and stored in Settings data.", "Ảnh được chuyển sang PNG và lưu trong dữ liệu cài đặt.")
choice("logoMode", "Logo type", "Loại logo", 1, [("Image", "Hình ảnh", 0), ("Text", "Văn bản", 1)])
text("logoText", "Logo text", "Văn bản logo", "BootVision")
button("pickLogoImage", "Choose image from Photos…", "Chọn ảnh từ Ảnh…")
button("clearLogoImage", "Remove chosen image", "Xóa ảnh đã chọn")
slider("logoSize", "Size", "Kích thước", 120, 20, 400)
slider("logoOffsetX", "Horizontal offset", "Lệch ngang", 0, -200, 200)
slider("logoOffsetY", "Vertical offset", "Lệch dọc", 0, -300, 300)
slider("logoOpacity", "Opacity", "Độ trong suốt", 1.0, 0.1, 1.0)
choice("logoAlign", "Alignment", "Căn chỉnh", 1, [("Left", "Trái", 0), ("Center", "Giữa", 1), ("Right", "Phải", 2)])
slider("logoLogGap", "Gap between logo and log", "Khoảng cách logo và log", 24, 0, 120)
group("Animation", "Hiệu ứng")
switch("animMove", "Move logo up", "Logo di chuyển lên trên", True)
slider("animDelay", "Delay before move (s)", "Chờ trước khi di chuyển (giây)", 0.8, 0.0, 5.0)
slider("animMoveDuration", "Move duration (s)", "Thời gian di chuyển (giây)", 1.6, 0.3, 6.0)
choice("animEasing", "Easing", "Kiểu chuyển động", 0, [("Ease in-out", "Mượt hai đầu", 0), ("Ease out", "Mượt cuối", 1), ("Linear", "Tuyến tính", 2), ("Spring", "Lò xo", 3)])
slider("animFadeIn", "Fade-in (s)", "Mờ dần vào (giây)", 0.6, 0.1, 3.0)
slider("animFadeOut", "Fade-out (s)", "Mờ dần ra (giây)", 0.6, 0.1, 3.0)
# ---------------- Log ----------------
group("Log groups", "Nhóm log", "Errors are always shown, even if their group is off.", "Lỗi luôn được hiển thị, kể cả khi nhóm bị tắt.")
switch("logShowSystem", "System info", "Thông tin hệ thống", True)
switch("logShowProcesses", "Processes", "Tiến trình", True)
switch("logShowDaemons", "Daemons", "Daemon", True)
switch("logShowSpringBoard", "SpringBoard", "SpringBoard", True)
switch("logShowTweaks", "Tweaks / ElleKit", "Tweak / ElleKit", True)
switch("logShowKernel", "Kernel", "Kernel", True)
switch("logShowStream", "System log stream (live)", "Luồng system log (trực tiếp)", True)
group("Log appearance", "Giao diện log", "Colors are hex, e.g. #FFFFFF.", "Màu dạng hex, ví dụ #FFFFFF.")
text("colorText", "Normal text color", "Màu chữ thường", "#FFFFFF")
text("colorError", "Error color", "Màu lỗi", "#FF3B30")
text("colorWarning", "Warning color", "Màu cảnh báo", "#FFD60A")
text("colorUnavailable", "Unavailable (N/A) color", "Màu mục không truy cập được", "#FF9F0A")
slider("logFontSize", "Font size", "Cỡ chữ", 9, 7, 14)
slider("logScrollDuration", "Scroll smoothness (s per update)", "Độ mượt cuộn (giây mỗi lần)", 0.12, 0.02, 0.5)
# ---------------- Language ----------------
group("Language", "Ngôn ngữ")
choice("language", "Language", "Ngôn ngữ", "en", [("English", "English", "en"), ("Vietnamese", "Tiếng Việt", "vi")])
# ---------------- Advanced ----------------
group("Advanced", "Nâng cao", "Maximum time is a safety cap: the overlay closes even if completion is never signalled.", "Thời gian tối đa là giới hạn an toàn: giao diện vẫn đóng dù không nhận được tín hiệu hoàn tất.")
slider("maxDuration", "Maximum display time (s)", "Thời gian hiển thị tối đa (giây)", 45.0, 5.0, 120.0)
slider("safetyThreshold", "Fail-safe: failed launches before auto-disable", "Fail-safe: số lần lỗi trước khi tự tắt", 2, 1, 5)
switch("streamExperimental", "Experimental system log stream", "Luồng system log thử nghiệm", False)
switch("overlaySecure", "Secure overlay window (private API)", "Cửa sổ overlay bảo mật (API riêng tư)", False)
choice("overlayLevel", "Overlay window level", "Mức cửa sổ overlay", 0, [("Standard", "Tiêu chuẩn", 0), ("Highest", "Cao nhất", 1)])
group("Fail-safe and resets", "Fail-safe và đặt lại",
      "Reset fail-safe clears crash-protection history: if BootVision was auto-disabled after a crash, it will be allowed to run again. Reset settings restores every option above to its default and removes the chosen logo image; it does NOT touch fail-safe history.",
      "Đặt lại fail-safe xóa lịch sử bảo vệ crash: nếu BootVision đã tự tắt sau một lần crash, nó sẽ được chạy lại. Đặt lại cài đặt đưa mọi tùy chọn về mặc định và xóa ảnh logo đã chọn; KHÔNG đụng tới lịch sử fail-safe.")
vi("Fail-safe status", "Trạng thái fail-safe")
items.append({"cell": "PSTitleValueCell", "label": "Fail-safe status", "get": "failsafeStatus:", "default": ""})
button("resetFailsafe", "Reset fail-safe…", "Đặt lại fail-safe…")
button("resetSettings", "Reset settings to defaults…", "Đặt lại cài đặt về mặc định…")
group("About", "Giới thiệu")
vi("Version", "Phiên bản")
items.append({"cell": "PSTitleValueCell", "label": "Version", "get": "versionString:", "default": ""})

# Preference controllers read 'defaults' from every specifier
for it in items:
    if it["cell"] in ("PSSliderCell",): it["defaults"] = D
root = {"items": items, "title": "BootVision"}
vi("BootVision", "BootVision")
vi("OK", "OK"); vi("Cancel", "Hủy"); vi("Done", "Xong")
vi("Auto-disabled after %ld failed launch(es). Tap Reset.", "Đã tự tắt sau %ld lần khởi chạy lỗi. Nhấn Đặt lại.")
vi("OK (active)", "Bình thường (đang hoạt động)")
vi("Image is too large or unreadable.", "Ảnh quá lớn hoặc không đọc được.")
vi("Settings reset.", "Đã đặt lại cài đặt.")
vi("Reset fail-safe?", "Đặt lại fail-safe?")
vi("Clears crash-protection history. If BootVision was auto-disabled after a crash it will run again at the next respring. Your settings are kept.", "Xóa lịch sử bảo vệ crash. Nếu BootVision đã tự tắt sau một lần crash, nó sẽ chạy lại ở lần Respring tiếp theo. Cài đặt của bạn được giữ nguyên.")
vi("Reset settings?", "Đặt lại cài đặt?")
vi("Restores all options to defaults and removes the chosen logo image. Fail-safe history is NOT changed.", "Đưa mọi tùy chọn về mặc định và xóa ảnh logo đã chọn. Lịch sử fail-safe KHÔNG bị thay đổi.")
vi("Reset", "Đặt lại")
vi("Experimental stream uses an undocumented private API that is not verified on this iOS version. Leave off unless you accept the risk.", "Luồng thử nghiệm dùng API riêng tư không có tài liệu, chưa xác minh trên phiên bản iOS này. Hãy để tắt trừ khi bạn chấp nhận rủi ro.")
vi("Fail-safe reset.", "Đã đặt lại fail-safe.")
vi("Logo image saved.", "Đã lưu ảnh logo.")
vi("Logo image removed.", "Đã xóa ảnh logo.")
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "Root.plist"), "wb") as f: plistlib.dump(root, f)
def esc(s): return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
for lang in ("en", "vi"):
    d = os.path.join(OUT, lang + ".lproj"); os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "BVLocalizable.strings"), "w", encoding="utf-8") as f:
        for k in sorted(VI): f.write('"%s" = "%s";\n' % (esc(k), esc(VI[k] if lang == "vi" else k)))
print("items:", len(items), "strings:", len(VI))
