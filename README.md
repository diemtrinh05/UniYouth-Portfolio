# UniYouth | Student activity management

![.NET 8](https://img.shields.io/badge/.NET-8-512BD4) ![Flutter](https://img.shields.io/badge/Flutter-mobile-02569B) ![SQL Server](https://img.shields.io/badge/SQL%20Server-2022-CC2927) ![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ED)

> Portfolio edition of UniYouth with a synthetic-data local demo. See the [publication checklist](PUBLICATION_CHECKLIST.md) for test scope and limitations.

## Project overview

UniYouth connects event organizers and students through a shared event, registration, attendance and activity-point platform. Students use a Flutter app; organizers use an ASP.NET Core MVC workspace. The API coordinates business rules, persistence and optional facial verification.

## Key features

- Event discovery, registration and participation history.
- Time-limited QR and GPS validation with optional face verification.
- Administrative event management, attendance monitoring and reporting.
- Attendance correction with scoped review, audit history and transactional point reconciliation.
- Annual personal point analytics grouped by month and event category.
- JWT sessions with refresh rotation, password recovery, notifications and support chat.

## Tech stack

ASP.NET Core 8 Web API and MVC, EF Core 8, SQL Server 2022, Flutter, Riverpod, Dio, Python, FastAPI and DeepFace/ArcFace. Docker Compose provides the local server environment.

## Screenshots

Final Web captures from a fresh Docker project populated with synthetic data.

| Dashboard | Event management |
| --- | --- |
| ![Dashboard](docs/screenshots/final/web-dashboard.png) | ![Events](docs/screenshots/final/web-events.png) |
| ![Attendance monitor](docs/screenshots/final/web-attendance.png) | ![Correction review](docs/screenshots/final/web-correction-reviewed-390.png) |

[Reports](docs/screenshots/final/web-report-detail.png) · [Correction awaiting review](docs/screenshots/final/web-correction-pending-390.png)

The final Android emulator profile also reached the student Home, points and annual analytics using the fresh SQL-backed API.

| Student home | Annual analytics |
| --- | --- |
| ![Android home](docs/screenshots/final/flutter-device-home.png) | ![Android analytics](docs/screenshots/final/flutter-device-analytics.png) |

See [testing evidence](docs/TESTING.md) for device and biometric limitations.

## Demo video

[Current Web demonstration (2:08, synthetic data)](docs/screenshots/final/final-web-demo.webm) · [Cross-platform demo walkthrough](docs/DEMO.md).

## System architecture

```mermaid
flowchart LR
  Student[Flutter / Dio] --> API[ASP.NET Core API]
  Browser[Admin browser] --> Admin[ASP.NET MVC]
  Admin -->|HttpClient| API
  API --> SQL[(SQL Server)]
  API --> Face[FastAPI Face Service]
  API --> Storage[(Upload volumes)]
```

See [components](docs/ARCHITECTURE.md), [ERD](docs/DATABASE.md) and [business flows](docs/BUSINESS_LOGIC.md).

## Getting started

Requirements are Git, Docker Desktop or Docker Engine with Compose v2, Linux containers, and PowerShell 7 on Linux/macOS. The final fresh-start test was performed on Windows with Docker Desktop and x64 SQL Server.

Windows PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File docker/setup-env.ps1
docker compose config --quiet
docker compose up -d --build --wait --wait-timeout 900 web-admin
```

Linux/macOS with PowerShell 7 installed:

```bash
pwsh -File docker/setup-env.ps1
docker compose config --quiet
docker compose up -d --build --wait --wait-timeout 900 web-admin
```

- Web Admin: http://localhost:5036
- API and development Swagger: http://localhost:5160
- Demo usernames: LOCALADMIN and LOCALMEMBER. Their unique local passwords are generated in your own `.env`.
- The core demo works without Face Service or Firebase. In the clean review copy, Face Service is opt-in. Once model terms are cleared, use `docker compose --profile face up -d --build --wait face-service` to enable it.

For Android development, install Flutter 3.47.5 (the tested SDK), Android SDK and JDK 17, compatible with Gradle 8.14. Windows may require Developer Mode for plugin symlinks:

```bash
cd mobile-app
flutter pub get --enforce-lockfile
flutter run --debug --dart-define=APP_ENV=dev --dart-define=API_BASE_URL=http://10.0.2.2:5160
```

The Android emulator alias is specific to the standard Android emulator. A physical device requires a reachable development API address and appropriate network configuration. Firebase push configuration is optional and excluded from the clean source copy. Use your authorized project configuration if enabling push notifications. See [Docker setup](DOCKER_GUIDE.md), [.env variable names](.env.example) and [development guide](docs/DEVELOPMENT_GUIDE.md).

## Testing

```bash
dotnet test backend-api/UniYouth.Api.Tests
dotnet build web-admin/UniYouth.Admin
cd mobile-app
flutter analyze
flutter test
```

The final local run includes a fresh Docker initialization, API integration, Chromium and Flutter checks. The [test report](docs/TESTING.md) records results and limitations. [GitHub Actions](https://github.com/diemtrinh05/UniYouth-Portfolio/actions) completed successfully for the portfolio release, including the publication-safety check. The portfolio has its own sanitized Git history; the development repository remains private.

## Performance

Historical local benchmark on 100,000 synthetic attendance records: p95 for the measured 50-worker query was reduced from 1244.61 ms to 1014.01 ms, throughput from 53.04 to 70.67 requests/s. These measurements describe the earlier tested workload. See [benchmark methodology and limitations](docs/PERFORMANCE.md).

## Documentation

- [Architecture](docs/ARCHITECTURE.md), [Database](docs/DATABASE.md), [API](docs/API.md), [Business logic](docs/BUSINESS_LOGIC.md)
- [Testing](docs/TESTING.md), [Security](docs/SECURITY.md), [License review](docs/THIRD_PARTY_REVIEW.md), [Development](docs/DEVELOPMENT_GUIDE.md)
- [Portfolio](docs/PORTFOLIO.md), [Interview guide](docs/INTERVIEW_GUIDE.md), [GitHub readiness](GITHUB_READINESS_REPORT.md)

## Known limitations

On-device attendance and face-positive evaluation require further controlled testing. The prior synthetic benchmark covers its specific measured workload. Semester policies and public redistribution rights require confirmation. The clean snapshot targets Android; additional platform scaffolds remain under review.

## License and credits

Original project and portfolio maintained by [diemtrinh05](https://github.com/diemtrinh05). Project-owned source code is licensed under the [MIT License](LICENSE). Third-party libraries, notices, assets and models retain their own terms. Pretrained model weights are not distributed. See [third-party review](docs/THIRD_PARTY_REVIEW.md) and legacy README (historical local reference).

## Contributions

The working tree builds on the upstream application's original modules with local Docker tooling, UI improvements, attendance correction, analytics, session reliability and QA. The [portfolio guide](docs/PORTFOLIO.md) distinguishes inherited work, earlier local upgrades and current fixes, with CV wording to use only for contributions you can substantiate.
