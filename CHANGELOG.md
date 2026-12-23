# Lịch sử thay đổi UniYouth

## Chưa phát hành · Làm sạch lịch sử local

- Bảo tồn 5 commit gốc và attribution, loại dữ liệu cá nhân/sinh trắc học, cấu hình riêng tư và tài nguyên chưa xác minh khỏi lịch sử dự kiến phát hành.
- Tích hợp bản code đã nâng cấp và MIT License cho mã nguồn thuộc quyền cấp phép của chủ dự án.
- Kiểm thử lại Docker/API/Admin/Flutter và publication scanner. GitHub remote chờ phê duyệt riêng.


## Chưa phát hành · Chuẩn bị công khai

- Chuẩn bị bản sao rà soát mã nguồn riêng không có Git history, dữ liệu sinh trắc học cũ, cấu hình Firebase hay secrets runtime.
- Mở rộng quy tắc ignore và kiểm tra an toàn theo thư mục; bảo toàn dữ liệu và lịch sử nguồn.
- Demo Docker dùng database khởi tạo tổng hợp; Face Service là tùy chọn trong bản sao công khai.
- Hoàn thiện hướng dẫn, attribution, điều kiện quyền sử dụng và checklist công khai.

## Chưa phát hành · Tối ưu chuyên sâu và điều chỉnh điểm danh

- Bổ sung yêu cầu điều chỉnh điểm danh, phạm vi thành viên/cán bộ/Admin, quyết định trong transaction, tính lại Participant points và audit.
- Giảm xử lý COUNT DISTINCT thừa ở snapshot, giữ phạm vi viện và thống kê hiện có; địa chỉ IP chỉ qua transport và trusted proxy cấu hình.
- Thêm lab dữ liệu riêng, generator 1.000/10.000/100.000 lượt, probe tải, thử nghiệm backup/restore và mẫu triển khai staging.
- Bổ sung kiểm thử backend, widget, luồng API và trình duyệt cho điều chỉnh điểm danh.

## Chưa phát hành · Kiểm thử hệ thống

- Bắt buộc hai trường tọa độ xuất hiện trong JSON điểm danh và thêm bốn ca xUnit.
- Gộp trạng thái sự kiện vào thống kê để bảng giám sát giảm một lời gọi backend. Đặt thời hạn request và ngừng tự làm mới khi mất phiên hoặc quyền.
- Thêm bài đo snapshot cục bộ có giới hạn, workflow kiểm thử PR, và hướng dẫn triển khai/rollback.

## Chưa phát hành · Độ tin cậy điểm danh

- Web Admin có bảng giám sát theo sự kiện, lấy số liệu từ API báo cáo với làm mới định kỳ và cập nhật thủ công.
- CSV đăng ký và điểm danh ghi dữ liệu có thể được diễn giải là công thức dưới dạng văn bản, đồng thời ghi rõ phạm vi trang hiện tại.
- Flutter kiểm ngữ cảnh sự kiện trước khi lấy GPS và bỏ qua phản hồi đến sau khi máy quét đóng.
- API tách giới hạn gọi requirements và submit, giảm dữ liệu ghi log và kiểm lại điều kiện khi cập nhật QR trong transaction.

## Chưa phát hành — 14–15/12/2026

- Bổ sung tải minh chứng có xác thực và kiểm quyền theo hội thoại. Tệp mới dùng volume riêng, tệp cũ có đường đọc tương thích. Mobile và Admin hiển thị tin nhắn gần nhất, cho phép đọc lịch sử và tải tệp.
- Sửa tràn nhãn nút mở máy quét QR trên màn hình Android hẹp, bổ sung kiểm thử widget ở chiều rộng 320 px.
- Xác thực JWT đối chiếu trạng thái tài khoản, vai trò và phạm vi hiện tại. SignalR kiểm quyền khi tham gia hội thoại và chọn người nhận theo quyền hiện tại.
- Cập nhật lượt QR có điều kiện trong transaction điểm danh. Báo cáo tổng hợp dùng SQL Server để lọc, gộp và phân trang.
- Face Service yêu cầu phát hiện khuôn mặt trong ảnh đầu vào, kiểm tra JPEG và embedding, giới hạn tác vụ chạy đồng thời. Đăng ký mới lưu embedding và metadata, đồng thời chuyển bản ghi đang hoạt động bằng transaction.
- Chuẩn hóa phản hồi lỗi nội bộ, giới hạn vòng quay log Docker và bổ sung hai smoke test local. SQL Server tiếp tục dùng baseline và volume sẵn có.
