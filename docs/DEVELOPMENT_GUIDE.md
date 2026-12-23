# Development guide
Use Docker Desktop and Compose for API, SQL Server, MVC Admin and Face Service. The Flutter Android client requires a Flutter SDK, Android SDK/JDK and emulator/device; the backend runtimes are containerized. CI declares .NET 8 and Flutter 3.47.5. See [Docker instructions](../DOCKER_GUIDE.md) and [README](../README.md).

Windows uses `powershell -ExecutionPolicy Bypass -File docker/setup-env.ps1`; Linux/macOS use `pwsh -File docker/setup-env.ps1` if PowerShell 7 is installed. The final fresh-copy test used Windows Docker Desktop on x64; SQL Server's Linux image architecture requires an appropriate host/runtime. Development Android builds use the emulator's host alias or a reachable LAN endpoint. Release-mode builds reject an explicitly configured loopback API URL.

The verified mobile SDK is Flutter 3.47.5 (Dart 3.13.4), matching CI. The lockfile records this SDK's resolved transitive pins. A full fresh Windows Flutter checkout resolved packages with `flutter pub get --enforce-lockfile`, then reported that plugin symlinks required Windows Developer Mode. Use the Android-only toolchain or enable the required Windows development setting yourself before running the full fresh checkout.

## Configuration
| Variable family | Purpose |
|---|---|
| MSSQL_SA_PASSWORD, UNIYOUTH_DB_NAME, UNIYOUTH_DB_APP_PASSWORD | SQL initialization and app account |
| UNIYOUTH_JWT_KEY, UNIYOUTH_JWT_ISSUER, UNIYOUTH_JWT_AUDIENCE, UNIYOUTH_JWT_EXPIRE_MINUTES, UNIYOUTH_REFRESH_EXPIRE_DAYS | Session policy |
| UNIYOUTH_DEMO_ADMIN_PASSWORD, UNIYOUTH_DEMO_MEMBER_PASSWORD | Local demo identities |
| API_BIND_IP, API_PORT, API_ENVIRONMENT, API_PUBLIC_URL, ADMIN_BIND_IP, ADMIN_PORT, ADMIN_PUBLIC_URL, SQL_BIND_IP, SQL_PORT | Local ports and addresses |
| FACE_SERVICE_URL, FACE_SERVICE_TIMEOUT_SECONDS, LIVENESS_SERVICE_TIMEOUT_SECONDS | Face integration |
| GOOGLE_MAPS_API_KEY, SMTP_HOST, SMTP_PORT, SMTP_USERNAME, SMTP_PASSWORD, SMTP_FROM_EMAIL | Optional integrations |

Generate local .env using docker/setup-env.ps1 and validate with docker compose config --quiet. Never copy credentials into screenshots or documentation. Compose volumes preserve SQL and upload state. Use docker compose stop when pausing. The performance lab uses compose.perf.yaml and its own generated environment, not main demo data. For schema changes, create a forward SQL script, verify on an isolated DB and back up before applying elsewhere.

On a memory-constrained development machine, `docker compose up -d --build --wait web-admin` starts Admin and its SQL/API dependencies. Start the heavier biometric service separately with `docker compose up -d --build face-service` when you are ready to test face-dependent workflows. The full default Compose command still starts all four application services.

## Public review snapshot

The separate review copy targets Android and excludes Firebase configuration. The core demo runs without Firebase or facial verification. Its Face Service has an opt-in Compose profile. Start it after confirming the model terms using `docker compose --profile face up -d --build --wait face-service`. The original tree retains the earlier Compose defaults. The clean Android checkout resolved its locked dependencies and passed Flutter analysis and 156 tests. See the [publication checklist](../PUBLICATION_CHECKLIST.md).
