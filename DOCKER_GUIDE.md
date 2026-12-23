# Chạy UniYouth với Docker

## Bản sao chuẩn bị công khai

Để chạy demo cốt lõi, chỉ cần Docker Desktop/Engine với Linux containers, Compose V2 trên máy hỗ trợ x64 SQL Server. Tại gốc source sạch:

```powershell
powershell -ExecutionPolicy Bypass -File docker/setup-env.ps1
docker compose config --quiet
docker compose up -d --build --wait --wait-timeout 900 web-admin
```

Web Admin dùng http://localhost:5036; API/Swagger dùng http://localhost:5160. Tài khoản `LOCALADMIN` và `LOCALMEMBER` có mật khẩu riêng do script tạo trong `.env`. Không đưa file này lên GitHub. Khi dùng Linux/macOS có PowerShell 7, thay lệnh đầu bằng `pwsh -File docker/setup-env.ps1` trên host/runtime hỗ trợ SQL Server x64. `docker compose stop` dừng các service và giữ volume.

Trong bản sao này Face Service có profile `face`, cần xác nhận quyền sử dụng model trước khi bật bằng `docker compose --profile face up -d --build --wait face-service`. Firebase push configuration đã loại khỏi bản sao. Android vẫn có thể dùng API demo, với Flutter và Android SDK/JDK cài trên host. Xem [README](README.md) và [publication checklist](PUBLICATION_CHECKLIST.md). Các mục bên dưới là hướng dẫn stack kế thừa, bao gồm tùy chọn Face.

## Cập nhật API và Web Admin trên stack đã chạy

Chạy tại gốc repo sau khi xác nhận SQL Server và Face Service đang healthy. Hai lệnh này build và cập nhật ứng dụng bằng các volume hiện có.

```powershell
docker compose config --quiet
docker compose build backend-api web-admin
docker compose up -d --no-deps --wait backend-api web-admin
docker compose ps
python docker/smoke_ui.py
```

Smoke Web kiểm quyền truy cập, trạng thái HTTP và đối chiếu số liệu bảng giám sát với API. Script `python docker/smoke_upgrade.py --local-demo` tạo dữ liệu tổng hợp có lưu vào cơ sở dữ liệu demo và chỉ dùng cho stack cục bộ dành cho kiểm thử. Kết quả kiểm thử (historical local reference).

## 1. Môi trường

Sử dụng Docker Desktop với Linux containers hoặc Docker Engine có Compose V2 tương thích. Stack SQL Server chọn Linux x86-64 và SQL Server 2022 Developer cho môi trường phát triển. Máy host chỉ cần Docker để chạy phần server. Lần build và lần warm-up Face Service đầu tiên cần Internet để tải image, dependencies và trọng số mô hình. [Docker Desktop trên Windows](https://docs.docker.com/desktop/setup/install/windows-install/), [SQL Server trên Linux container](https://learn.microsoft.com/en-us/sql/linux/install-upgrade/quickstart-install-docker?view=sql-server-ver16).

```powershell
docker version
docker compose version
```

Nếu PowerShell không tìm thấy `docker` dù Docker Desktop đã chạy, mở terminal mới hoặc dùng CLI tại thư mục `resources\bin` của bản cài. Với bản cài theo tài khoản Windows, có thể thêm đường dẫn vào PATH cho riêng phiên terminal.

```powershell
$env:PATH = "$env:LOCALAPPDATA\Programs\DockerDesktop\resources\bin;$env:PATH"
docker version
```

## 2. Cấu trúc và vai trò

| Service | Vai trò | Nội bộ Docker | Host mặc định |
|---|---|---|---|
| `sql-server` | SQL Server 2022 Developer, lưu database vào volume | `sql-server:1433` | `127.0.0.1:11433` |
| `db-init` | Khởi tạo schema v4 và tài khoản tổng hợp trong database rỗng, hoàn tất rồi thoát với mã 0 | Kết nối `sql-server:1433` | — |
| `backend-api` | ASP.NET Core API, Swagger, SignalR và worker | `http://backend-api:8080` | [localhost:5160](http://localhost:5160) |
| `web-admin` | ASP.NET Core MVC, gọi API qua DNS nội bộ | `http://web-admin:8080` | [localhost:5036](http://localhost:5036) |
| `face-service` | FastAPI, ArcFace/DeepFace, lưu cache model vào volume | `http://face-service:8001` | Truy cập qua Docker network |

[compose.yaml](compose.yaml) tạo mạng riêng của project. SQL phải healthy trước khi `db-init` khởi chạy, và API chỉ bắt đầu sau khi initializer thành công. API readiness kiểm tra truy vấn bảng bằng tài khoản ứng dụng. Admin đợi API healthy. Face Service tải model và chạy warm-up độc lập, nên API và Admin vẫn khởi động khi đang chờ model. [Thứ tự khởi động trong Compose](https://docs.docker.com/compose/how-tos/startup-order/).

Các build context loại trừ SQL snapshot chứa dữ liệu, tệp mẫu sinh trắc, output build cũ và thiết lập môi trường cục bộ. API và Admin publish Release từ .NET SDK. Image Admin bổ sung đúng hai tệp local mà Razor tham chiếu và kiểm tra SHA256. [API Dockerfile](backend-api/Dockerfile), [Admin Dockerfile](web-admin/Dockerfile), [Face Dockerfile](backend-api/services/face-service/Dockerfile).

## 3. Tạo cấu hình và khởi động

Tại thư mục gốc, chạy lệnh sau cho lần thiết lập đầu. Script sinh credential khác nhau cho SQL, ứng dụng, JWT và hai tài khoản thử nghiệm. Nếu đã có `.env`, script giữ nguyên nội dung. [Mẫu biến môi trường](.env.example), [Script khởi tạo](docker/setup-env.ps1).

```powershell
.\docker\setup-env.ps1
docker compose config --quiet
docker compose up -d --build
docker compose ps -a
```

`docker compose config --quiet` kiểm tra cấu hình mà không in các giá trị bí mật. Giữ file `.env` riêng cho máy local. Tên biến theo chức năng:

| Nhóm | Biến |
|---|---|
| SQL | `MSSQL_SA_PASSWORD`, `UNIYOUTH_DB_NAME`, `UNIYOUTH_DB_APP_PASSWORD`, `SQL_BIND_IP`, `SQL_PORT`. Compose dựng connection string từ tên database và mật khẩu của `uniyouth_app`. |
| JWT | `UNIYOUTH_JWT_KEY`, `UNIYOUTH_JWT_ISSUER`, `UNIYOUTH_JWT_AUDIENCE`, `UNIYOUTH_JWT_EXPIRE_MINUTES`, `UNIYOUTH_REFRESH_EXPIRE_DAYS`. API và Admin dùng chung cấu hình issuer/audience/key. |
| HTTP | `API_BIND_IP`, `API_PORT`, `API_PUBLIC_URL`, `API_ENVIRONMENT`, `ADMIN_BIND_IP`, `ADMIN_PORT`, `ADMIN_PUBLIC_URL`. URL public dành cho browser hoặc thiết bị. Admin gọi API qua địa chỉ nội bộ `http://backend-api:8080`. |
| Face và tùy chọn | `FACE_SERVICE_URL`, `FACE_SERVICE_TIMEOUT_SECONDS`, `LIVENESS_SERVICE_TIMEOUT_SECONDS`, `GOOGLE_MAPS_API_KEY`, `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM_EMAIL`. Email, bản đồ Google và push cần cấu hình riêng khi kiểm thử. |
| Tài khoản dev | `UNIYOUTH_DEMO_ADMIN_PASSWORD` và `UNIYOUTH_DEMO_MEMBER_PASSWORD` chỉ dùng khi khởi tạo lần đầu. |

Có thể build riêng với `docker compose build`. Để đợi healthcheck của toàn stack, dùng `docker compose up -d --build --wait --wait-timeout 900`. Khi chỉ cần API, SQL và Admin, dùng `docker compose up -d --build web-admin`. Tên service phụ thuộc được Compose tự thêm.

## 4. Địa chỉ và tài khoản thử nghiệm

- Web Admin tại [localhost:5036](http://localhost:5036). Dùng `LOCALADMIN` và `UNIYOUTH_DEMO_ADMIN_PASSWORD` trong `.env`.
- API tại [localhost:5160](http://localhost:5160). Xem [liveness](http://localhost:5160/api/Auth/health), [readiness](http://localhost:5160/health/ready), [Swagger UI](http://localhost:5160/) và [Swagger JSON](http://localhost:5160/swagger/v1/swagger.json). Swagger được bật khi `API_ENVIRONMENT=Development`.
- Mobile dùng `LOCALMEMBER` và `UNIYOUTH_DEMO_MEMBER_PASSWORD`. Tài khoản này mang vai trò `DoanVien`.
- Face Service có `GET /health/ready` và các POST `/internal/face/{enroll,verify,liveness/check}` trên mạng Docker. Backend dùng địa chỉ `http://face-service:8001`.
- SQL Server dùng `127.0.0.1,11433`, database `UNIYOUTH_DB_NAME`, user ứng dụng `uniyouth_app` với mật khẩu tương ứng trong `.env`. SSMS hoặc client cần bật tùy chọn tin cậy chứng chỉ phát triển cục bộ. Dùng `sa` riêng cho quản trị.

Từ PowerShell có thể kiểm tra SQL mà không đưa mật khẩu vào lệnh host hoặc lịch sử terminal:

```powershell
docker compose exec -T sql-server sh -c 'SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b -Q "SELECT @@VERSION"'
```

## 5. Schema và dữ liệu mẫu

Dự án dùng EF Core với schema SQL có sẵn. [schema-v4.sql](backend-api/docker/schema-v4.sql) chỉ chứa DDL lấy từ snapshot v4, gồm 34 bảng và 2 view. View tổng điểm dùng `Users.Code` theo schema và entity hiện tại. Initializer dùng tên database đã kiểm tra, tạo schema và seed trong transaction, rồi ghi dấu phiên bản để bỏ qua trong lần chạy sau. Database có bảng hoặc view sẵn mà thiếu dấu phiên bản sẽ bị từ chối. Seed gồm bốn role, hai tài khoản tổng hợp, một loại sự kiện, bảy loại thông báo và một bộ viện–đơn vị–chức vụ để thử tạo tài khoản. SQL Server chạy với volume riêng. API dùng login có quyền đọc/ghi dữ liệu trong database ứng dụng.

Giữ thông tin kết nối của volume đã tạo. Khi thay giá trị mật khẩu database trong một hệ thống đang chạy, cập nhật login trong SQL bằng quy trình quản trị trước khi đổi cấu hình của API. Việc sửa biến trong `.env` chỉ thay giá trị cho tiến trình lúc tạo container.

## 6. Bật và kiểm tra Face Service

```powershell
docker compose up -d --build face-service
docker compose logs -f face-service
docker compose exec -T face-service python -c "from urllib.request import urlopen; print(urlopen('http://127.0.0.1:8001/health/ready').read().decode())"
```

Model được lưu trong volume `face-models`. Lần đầu warm-up có thể mất vài phút tùy tốc độ tải. Để kiểm tra luồng end-to-end, tạo sự kiện có bật face verification và dùng dữ liệu thử nghiệm tổng hợp. Mạng Docker cho phép API gọi service theo DNS nội bộ.

## 7. Kết nối Flutter

Project gọi API qua `APP_ENV` và `API_BASE_URL` trong [ApiConfigService](mobile-app/lib/services/config/api_config_service.dart). Với Android Emulator chuẩn, địa chỉ máy host là `10.0.2.2`. Dùng build debug để cho phép HTTP local qua cấu hình mạng Android debug. Với Gradle wrapper 8.14 và AGP 8.11.1 trong repo, chọn JDK 17 cho Android. [Gradle 8.14](https://docs.gradle.org/8.14/userguide/compatibility.html#java), [Android Gradle Plugin 8.11](https://developer.android.com/build/releases/agp-8-11-0-release-notes#compatibility).

```powershell
Set-Location mobile-app
flutter pub get
flutter run --debug --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://10.0.2.2:5160
```

Nếu Android Emulator không vào được địa chỉ host trên máy Windows, dùng `adb reverse tcp:5160 tcp:5160` với emulator đang kết nối. Trong màn `Dev API Config` của bản debug, lưu Server IP là `127.0.0.1` rồi nhấn `Thử lại` ở màn khởi động. Nếu có nhiều thiết bị, chỉ định emulator bằng `adb -s <serial>`. Thiết lập reverse cần thực hiện lại khi bắt đầu phiên emulator mới.

Với điện thoại thật cùng mạng LAN, đặt `API_BIND_IP` trong `.env` thành địa chỉ IPv4 của máy chạy Docker, đặt `API_PUBLIC_URL=http://<IP-LAN>:5160` và chạy `docker compose up -d backend-api web-admin` để áp cấu hình. Chỉ mở cổng API 5160 trên Windows Firewall cho mạng dev đáng tin cậy nếu cần. Test URL `http://<IP-LAN>:5160/api/Auth/health` từ trình duyệt điện thoại rồi chạy Flutter với `API_BASE_URL` tương ứng. Đăng nhập bằng `LOCALMEMBER`, mở sự kiện và cấp quyền camera, vị trí chính xác khi màn quét QR yêu cầu. Manifest khai báo camera, coarse/fine location và thông báo. [Android manifest](mobile-app/android/app/src/main/AndroidManifest.xml), [Mạng bản debug](mobile-app/android/app/src/debug/res/xml/network_security_config.xml).

## 8. Log, restart và dữ liệu

```powershell
docker compose ps -a
docker compose logs --tail 100 db-init
docker compose logs -f backend-api web-admin face-service
docker compose restart backend-api web-admin
docker compose stop
docker compose start
docker compose down
```

`stop` giữ container và volume. `down` bỏ container và mạng, vẫn giữ volume khi dùng lệnh trên. Sau `down`, dùng `docker compose up -d`. Các volume gồm `sql-data` cho database, `uploads` cho avatar, ảnh sự kiện và tệp cũ, `private-uploads` cho tệp chat mới, `admin-keys` cho khóa Data Protection và `face-models` cho cache mô hình. Tùy chọn `down -v` xóa các volume của project, bao gồm dữ liệu.

Compose xoay log mỗi service theo ngưỡng 10 MiB, tối đa ba tệp. Face Service mặc định cho hai tác vụ inference chạy đồng thời trong mỗi tiến trình. Với cấu hình riêng cho container Face có thể đặt `FACE_SERVICE_MAX_CONCURRENT_REQUESTS` trong phần `environment` và kiểm tra mức RAM, CPU và thời gian phản hồi trước khi tăng. Tệp chat được tải qua API kiểm quyền hoặc qua proxy Web Admin cùng nguồn.

### Sao lưu và khôi phục

Trước khi nâng phiên bản SQL hoặc chuyển máy, tạo bản backup SQL Server bằng `BACKUP DATABASE ... WITH CHECKSUM` vào thư mục mà tài khoản tiến trình SQL ghi được, sau đó chuyển bản backup ra khỏi container và kiểm tra bằng `RESTORE VERIFYONLY ... WITH CHECKSUM`. Sao lưu đồng bộ cả hai volume tệp `uploads` và `private-uploads`, vì SQL chỉ giữ tham chiếu. Lưu bản backup ở nơi có kiểm soát truy cập. Diễn tập restore vào database riêng, xác định đúng logical file name bằng `RESTORE FILELISTONLY`, cấu hình `MOVE` tới đường dẫn riêng rồi kiểm tra API trước khi chuyển kết nối. Lưu thủ tục này cho lúc vận hành. Đợt nâng cấp chỉ kiểm tra giữ dữ liệu qua recreate bằng volume đang dùng. [SQL Server backup](https://learn.microsoft.com/sql/relational-databases/backup-restore/back-up-and-restore-of-sql-server-databases).

### Chạy smoke test

```powershell
python docker/smoke_upgrade.py --local-demo
Get-Content -Raw docker/smoke_face.py | docker compose exec -T face-service python -
```

Smoke test API dùng tài khoản seed trong `.env`, tạo hai tài khoản, một hội thoại và một sự kiện giả lập mới mỗi lần chạy. Dùng cờ `--local-demo` trên database demo local. Kiểm thử Face dùng ảnh hình học do script tạo. Xem Báo cáo kiểm thử (historical local reference).

## 9. Xử lý sự cố

| Triệu chứng | Cách kiểm tra |
|---|---|
| Docker CLI không kết nối được engine | Mở Docker Desktop, chọn Linux containers, đợi `docker version` hiển thị mục Server. Kiểm tra đúng Docker context. |
| Port đang được dùng | Sửa `API_PORT`, `ADMIN_PORT` hoặc `SQL_PORT` trong `.env`. Đồng bộ các URL public và Flutter nếu chúng đã được cấu hình tường minh. |
| SQL unhealthy hoặc `db-init` thoát khác 0 | Xem log hai service. Xác minh mật khẩu của volume hiện có, mức tài nguyên và trạng thái database đích. Dùng DB dev rỗng cho baseline lần đầu. |
| API healthy nhưng Admin quay về đăng nhập | Kiểm tra JWT issuer, audience, key, kết nối internal URL và chính sách cookie. Stack mặc định phục vụ HTTP trên loopback. Nếu triển khai qua mạng ngoài, cấu hình HTTPS và cookie Secure. |
| Swagger trả 404 | Kiểm tra `API_ENVIRONMENT=Development`, sau đó recreate API. |
| Face Service restart hoặc chưa healthy | Xem log tải model và warm-up. Kiểm tra mạng truy cập nguồn model, dung lượng đĩa và bộ nhớ. Có thể khởi động riêng `web-admin` để dùng phần còn lại của hệ thống trong khi xử lý. |
| Flutter báo không kết nối hoặc không build | Dùng địa chỉ đúng của thiết bị, test endpoint health trước. Nếu Flutter SDK hiện tại lệch lockfile, dùng bản phù hợp hoặc resolve dependencies trong bản sao Android dùng để thử. Trên Windows, build từ repo đa nền tảng có thể cần Developer Mode để Flutter tạo plugin symlink. |

## 10. Kết quả baseline Docker ngày 14/12/2026

Các bước dưới ghi lần dựng Docker trước đợt hardening. Đối chiếu kết quả hiện tại trong Test Report (historical local reference). Riêng kết quả Face trên ảnh tổng hợp ở baseline không được dùng làm bằng chứng nhận diện dương tính sau khi bật yêu cầu phát hiện mặt.

- Docker Engine Linux 29.10.1 và Compose V2 2.40.3. Lệnh `up -d --build --wait` đã dựng và chạy stack. Bốn service dài hạn đều đạt healthcheck. `db-init` hoàn tất với mã 0.
- Image được build là `uniyouth/backend-api:local`, `uniyouth/web-admin:local`, `uniyouth/db-init:local` và `uniyouth/face-service:local`. SQL dùng image Microsoft, đọc được phiên bản SQL Server 2022 Developer **16.0.4335.5**.
- API đã kiểm tra Swagger và readiness, đăng nhập Admin/Đoàn viên, làm mới JWT, chặn thành viên thường vào API quản trị, tạo tài khoản thử và đăng nhập lần đầu, tạo sự kiện, đăng ký, sinh QR, điểm danh với tọa độ giả lập, cộng 5 điểm, đọc lịch sử, thông báo và mở hội thoại hỗ trợ. Cả 8 backend test hiện có đã qua trong .NET SDK container.
- Web Admin đã đăng nhập qua form có antiforgery và tải dashboard, sự kiện, người dùng, hội thoại cùng các tệp JavaScript cục bộ cần thiết. Dashboard hiển thị sự kiện tạo từ API.
- SQL đã kiểm đủ 34 bảng, 2 view và hai tài khoản thử nghiệm. Event, đăng ký và hội thoại còn trong volume sau khi restart SQL Server. Lần khởi tạo tiếp theo nhận diện marker và giữ dữ liệu.
- Face Service đã warm-up ArcFace trên CPU, enroll và verify trả `Matched` với chân dung minh họa tổng hợp, và trả `BlurryImage` cho ảnh trống trong luồng liveness. API .NET chuyển lỗi chất lượng từ Face Service thành HTTP 400 như thiết kế. Lần tải tự động trọng số ban đầu vượt thời gian chờ cũ trên máy này, nên đã tải trước file ArcFace từ bản phát hành chính thức, kiểm tra kích thước/dữ liệu HDF5 và checksum khi chép, rồi lưu vào volume `face-models`.
- APK debug đã build với Gradle 8.14 và JDK 17 rồi cài trên Android Emulator API 35. Đã đăng nhập từ giao diện, xem sự kiện tạo qua Docker API tại `10.0.2.2:5160`, mở màn quét QR, cấp quyền camera và xác nhận camera đang được ứng dụng sử dụng. Điểm danh QR/GPS đã được kiểm thử qua API với tọa độ giả lập. Cấp quyền GPS trong app và quét mã bằng thiết bị thật chưa được kiểm thử. Sáu Flutter test về cấu hình API và hợp đồng Auth datasource đã qua. Build và test dùng bản sao Android riêng để resolve dependency theo SDK trên máy, giữ nguyên file khóa của repo. Email/OTP, bản đồ Google và push chưa được kiểm thử.

Các tệp mới chính gồm [Compose](compose.yaml), ba Dockerfile và ba `.dockerignore` theo build context, [.env.example](.env.example), [.gitignore](.gitignore), [setup-env.ps1](docker/setup-env.ps1), [DB initializer](backend-api/docker) và tài liệu này. Ba tệp nguồn có sẵn được chỉnh sửa gồm [API Program](backend-api/UniYouth.Api/Program.cs) thêm readiness, [Admin Program](web-admin/UniYouth.Admin/Program.cs) cấu hình Session và HTTP trong container, và [Face app](backend-api/services/face-service/app/main.py) thêm readiness sau warm-up. DDL Docker sửa view còn dùng tên cột cũ `StudentCode`. Snapshot SQL gốc được giữ nguyên.
