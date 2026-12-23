# Portfolio / Hồ sơ dự án

## Scope and ownership

UniYouth is based on [diemtrinh05/UniYouth](https://github.com/diemtrinh05/UniYouth). The upstream project already included event management, mobile attendance, face verification and points. Earlier local development added Docker orchestration, UI redesign, monitoring, quality checks and performance experiments. Later local work added scoped correction and point reconciliation, annual analytics, session reliability and publication documentation.

The current work was assisted by Codex. The user's independent contribution has not been verified. Use the following project-description and interview templates only after identifying the work personally performed, reviewed, understood and demonstrated. A tool's automated implementation should be described accurately as assisted work where relevant.

## Short project description

A student event and attendance platform combining ASP.NET Core, SQL Server, Flutter and a Python face service. It supports scoped attendance reviews, point reconciliation, personal analytics and reproducible local testing.

## CV tiếng Việt (điều chỉnh theo đóng góp thực tế)

- Tham gia phát triển và kiểm thử hệ thống quản lý hoạt động sinh viên với ASP.NET Core, Flutter, SQL Server và FastAPI.
- Có thể trình bày luồng điều chỉnh điểm danh có audit, quyền xét duyệt và tính lại điểm hoạt động trong transaction.
- Thực hiện hoặc tìm hiểu các ca kiểm thử cạnh tranh, phân quyền và tích hợp dữ liệu trên môi trường Docker.
- Trình bày kết quả đo truy vấn trên 100.000 bản ghi tổng hợp (đợt benchmark trước, 50 worker): p95 1.244,61 ms xuống 1.014,01 ms. Chỉ ghi như đóng góp cá nhân nếu đã trực tiếp thực hiện và giải thích được phương pháp.

## English CV (adapt to verified personal responsibilities)

- Contributed to a student activity platform built with ASP.NET Core, Flutter, SQL Server and a Python face service.
- Explain and demonstrate scoped attendance correction, transactional point reconciliation and annual analytics.
- Reviewed or exercised concurrent requests, access control and local Docker integration tests.
- Optional verified performance contribution: reduced p95 from 1244.61 ms to 1014.01 ms in the earlier 50-worker query benchmark using 100,000 synthetic attendance records.

## LinkedIn

UniYouth is a portfolio project for student activity management. It combines event registration, QR/GPS-based attendance, optional face verification, scoped correction, points and reporting. The local QA workflow includes a reproducible Docker setup, automated tests and a synthetic benchmark. Public release depends on ownership and sample-data review.

## Phần giới thiệu 1–2 phút

UniYouth giúp người tổ chức quản lý sự kiện sinh viên, từ đăng ký đến điểm danh và tổng kết điểm. Flutter và Web Admin dùng chung ASP.NET Core API trên SQL Server, còn nhận diện khuôn mặt là một dịch vụ Python riêng. Ca nghiệp vụ đáng trình bày là điều chỉnh một lượt điểm danh sau khi sự kiện đã đóng. Người quản lý có quyền phù hợp xét duyệt, kết quả gốc được lưu audit và điểm được tính lại trong cùng giao dịch. Trong lần kiểm thử cuối, hai yêu cầu duyệt đồng thời chỉ có một thành công; điểm thay đổi từ 0 lên 7 rồi trở về 0 khi duyệt điều chỉnh ngược trên Web. Thống kê Flutter sử dụng số điểm từ API. Tôi sẽ phân biệt các phần mã nguồn kế thừa và phần mình thực sự tham gia, sau đó giải thích quyết định sử dụng transaction, unique index, session version và Docker. Đây là dự án portfolio chạy local, còn nghiệm thu nhận diện dương tính và Android thiết bị thực cần dữ liệu và môi trường phù hợp.

## Evidence and limitations

[Final tests](TESTING.md), [historical measured performance](PERFORMANCE.md), [source/asset rights](THIRD_PARTY_REVIEW.md), [publication conditions](../GITHUB_READINESS_REPORT.md). Avoid claims of production deployment, verified biometric accuracy or production capacity.
