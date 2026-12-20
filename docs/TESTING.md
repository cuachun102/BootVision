# Checklist kiểm thử trên thiết bị (chưa thực hiện)

Đánh dấu và ghi kết quả thật. Không điền "đạt" nếu chưa chạy.

**Test 1 Basic:** [ ] cài .deb · [ ] `grep BootVision` trong `vmmap`/ElleKit log cho thấy dylib nạp vào SpringBoard · [ ] mục BootVision hiện trong Settings · [ ] đổi cài đặt, Respring, giá trị được áp dụng.
**Test 2 Apple Boot:** [ ] Respring → logo Apple chính giữa, log dưới, cùng xuất hiện · [ ] chữ lỗi đỏ · [ ] tự đóng · [ ] không chặn chạm.
**Test 3 Custom Boot:** [ ] chọn ảnh PNG có alpha · [ ] logo văn bản · [ ] di chuyển lên mượt · [ ] căn trái/giữa/phải, kích thước, độ trong suốt, khoảng cách.
**Test 4 Log engine:** [ ] các dòng có nhãn HIST/LIVE đúng · [ ] có dòng N/A khi nguồn bị từ chối (kernel, stream) · [ ] thứ tự giây-từ-boot tăng dần trong lô đầu · [ ] tự cuộn · [ ] không có dòng giả.
**Test 5 Stability:** [ ] Respring 20 lần · [ ] CPU SpringBoard về nền sau khi overlay đóng · [ ] RAM không tăng sau mỗi lần · [ ] kill SpringBoard khi overlay đang hiện ⇒ lần sau bỏ qua 1 lần; lặp lần 2 ⇒ tự vô hiệu · [ ] Reset fail-safe hoạt động · [ ] file DISABLE hoạt động.
**Test 6 Full reboot:** [ ] reboot, chưa jailbreak: không có gì (đúng thiết kế) · [ ] chạy Dopamine: overlay hiện sau khi SpringBoard lên, loại "reboot" · [ ] ghi lại những nguồn bị N/A.
