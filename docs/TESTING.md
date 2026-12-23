# Final testing evidence — 20 December 2026

## Rewritten-history release candidate — latest local validation

| Check | Result |
|---|---|
| Original history filtering | PASS — five commits retained; 47 identified paths and two personal contact values removed |
| History audit | PASS — no flagged path in the rewritten history |
| Source comparison | PASS — 957 development code/test/tooling paths byte-identical to the approved review |
| Docker / fresh SQL initialization | PASS — core services healthy, initializer exit 0 |
| Backend / Web Admin Release builds | PASS |
| Backend xUnit | PASS — 17/17 |
| Flutter dependency lock / analyzer / tests | PASS — no analyzer issues, 156/156 |
| Android debug APK (without Firebase) | PASS — JDK 17, Gradle 8.14; not run on a connected device |
| API smoke / Web UI smoke | PASS — core flows and Web routes; preset edit skipped without fixture |
| Swagger / readiness | PASS — 70 paths, HTTP 200, no personal contact email |
| Face dependency build | PASS — no model weights downloaded or tested |
| JavaScript / Python syntax | PASS |
| GitHub-hosted CI | Pending authorized remote update |

QA uses isolated synthetic SQL data and Docker ports/volume; the production development tree is untouched. The Android build used a QA workspace verified against every tracked Android source path, and no artifact is committed. Older sections below remain historical evidence.


## Existing GitHub repository update candidate

The new `UniYouth-existing-release-review` directory was regenerated from the latest local code, and a separate QA copy with a fresh SQL volume, independent Compose project/image tags, generated environment and isolated ports was tested. The existing private GitHub repository and development database were untouched. No Firebase client file or facial fixture was present; Face model loading was disabled.

| Check | Result |
|---|---|
| Source manifest and latest Web / Flutter / API tests | PASS. No missing eligible functional files; all Web and Flutter source byte-identical to the development working tree. |
| Directory publication-safety | PASS, 976 text files. SQL UTF-16 handling and exclusion checks were strengthened. |
| Compose core / DB / Release images | PASS, fresh DB initializer exit 0, SQL/API/Admin healthy. |
| Backend xUnit | PASS 17/17. |
| Flutter lockfile / analyze / test | PASS, zero analyzer issues, 156/156. |
| Android debug APK without Firebase configuration | PASS, direct Gradle 8.14 assembleDebug using JDK 17 on this candidate. Existing SDK/Gradle deprecation warnings. Not exercised on a connected Android device. |
| API and UI smoke | PASS, synthetic login, chat, private download, SignalR, rate limit, event/attendance/point concurrency, session lifecycle, Web routes and report figures. Location preset edit was skipped because the fresh demo does not seed a preset. |
| Face dependency image | PASS, build, Python source compile and dependency metadata. Model loading not exercised. |
| Swagger/API readiness/Admin | PASS, 70 paths, API contact email absent, HTTP 200 readiness and Admin. |
| Git history and hosted CI | BLOCKED until owner-approved filtering of a local clone and authorized remote update. |

The QA stack was stopped with volumes preserved. No QA runtime secret, APK, SQL data or log belongs to the intended Git tree.

## Publication candidate verification

A separate QA copy of the history-free and sanitized candidate was used, with a fresh SQL volume, different Compose project/ports/image tags and generated local secrets. Firebase configuration and biometric payloads were absent. Face model loading was disabled.

| Check | Result |
|---|---|
| Compose, SQL baseline and demo accounts | PASS, fresh DB initializer exited successfully and SQL/API/Web healthchecks passed. |
| Backend and Web Admin Release images | PASS, including rebuilt backend after Swagger contact cleanup. |
| Backend xUnit | PASS, 17/17. |
| Flutter locked dependencies / analyze / test | PASS, 156/156 tests and no analyzer issues. |
| Android debug APK without Firebase configuration | PASS, direct Gradle 8.14 assembleDebug with JDK 17. The first Flutter CLI attempt selected incompatible JDK 25; the retry used JDK 17 in QA only. Existing SDK/deprecation warnings remain. No Android device was connected to exercise this APK. |
| API smoke | PASS, login, private chat and downloads, SignalR, rate limit, registration and concurrent QR/GPS, SQL figures, token rotation/revocation and disabled-user denial. |
| Web UI smoke | PASS, core routes and API/SQL figures; location preset edit was not exercised because a preset fixture was absent. |
| Swagger, API readiness, Web | PASS, Swagger exposes 70 paths, no inherited contact email; readiness and Admin returned HTTP 200. |
| Face dependency build | PASS, image built; source compiled in memory and package metadata checked. The pretrained model was not loaded. |
| Positive biometric verification, hosted CI and full device journey | BLOCKED, awaiting relevant rights/configuration or environment. |

No binary or runtime environment file from QA is part of the review candidate. The QA stack was stopped with volumes retained after the checks. See [publication checklist](../PUBLICATION_CHECKLIST.md). Earlier tests below remain historical evidence.

## Environment and scope

A fresh source-only copy was created from the current working tree using the Git file list and ignore rules. Docker project uniyouth-final-qa used new SQL/upload/model volumes and generated local credentials. Host ports were 25160 (API), 25036 (Admin) and 21433 (SQL). The existing local and performance-lab containers and databases were not modified. Backend and Web images were built from the fresh copy. The mobile source was tested and compiled from the Android SDK/package-cache workspace with the final changed Dart files copied into it.

| Check | Current result |
|---|---|
| Docker config, build and up | PASS; isolated SQL Server, API, Web and Face all reached healthy; db-init completed |
| Fresh initialization and demo accounts | PASS; API and Admin login |
| Backend Release unit tests | PASS 17/17 in .NET 8 SDK container after refresh concurrency guard |
| Web Release build | PASS via Docker publish |
| Flutter tests | PASS 156/156, final source with cached dependencies |
| Clean Flutter dependency setup | Dependency resolution with --enforce-lockfile succeeded; plugin symlink setup was BLOCKED by Windows Developer Mode. The Android-cache workspace was used for compilation and tests. |
| Flutter analyzer | PASS, no issues for lib and the project test directories |
| Flutter Android Release APK | PASS; split ARM64, development signing; 42,278,210 bytes; no hardcoded API override |
| Flutter Android Profile APK | PASS; x64, 95,481,798 bytes; isolated QA emulator URL |
| Swagger | PASS 70 paths; public login and protected analytics metadata checked |
| API smoke | PASS login, registration, QR/GPS concurrency, rate limit, refresh rotation/revoke, disabled-user restriction, chat and scoped report |
| Browser | PASS 27 initial Chromium route cases, location edit after generating a fixture, and actual correction review at 390 px |
| UI HTTP route smoke | PASS available routes and API/data reconciliation; location edit subsequently covered by Chromium |
| Face service | PASS readiness, synthetic no-face enrollment/liveness, malformed Base64, MIME mismatch, pixel limit, non-finite embedding and safe 422 |
| Android emulator profile | PASS demo login, Home, points summary and annual analytics (five points, matching the live SQL-backed API) |
| Android cold session restoration and history navigation | BLOCKED during the follow-up restart by repeated emulator System UI ANR. Session data was preserved; [blocking screen](screenshots/final/android-emulator-restart-blocked.png). |
| Face positive recognition and physical camera/GPS/QR | NOT TESTED; no consented positive dataset used |
| Hosted GitHub Actions | NOT RUN; publication-safety scan currently identifies inherited data |
| Current load benchmark | NOT RUN; historical measured conditions in PERFORMANCE.md |
| NuGet advisory listing | PASS within selected advisory source; API and Web Admin reported no vulnerable packages at the time of the check |
| Mermaid syntax and Markdown links | PASS 13 Mermaid diagrams across root and docs; relative links had zero missing targets |
| Demo video | PASS Web-only 2:08 at 1280×800, 25 fps; [video](screenshots/final/final-web-demo.webm) |

## End-to-end correction and analytics

A synthetic event and participant point configuration were created in the fresh QA DB. The member submitted an out-of-radius GPS request, which produced an invalid attendance. Another user could not submit its correction; duplicate pending requests returned 409. Approval of a still-open event was refused. After closing the event, two concurrent approval requests returned 200 and 409. Member history became valid, the net points increased from 0 to 7, and analytics matched both monthly and category totals.

Chromium later approved a reversal through Web Admin at 390 px. The member history became invalid again and API annual analytics returned net 0. A direct read-only SQL check confirmed two retained correction audit snapshots and a zero-balance ledger row.

A separate same-member check-in race on the fresh database returned 200 and 400, with a single five-point award. The final API refresh race initially returned two HTTP 200 responses for one token; adding the EF Core RevokedAt concurrency predicate and handling its conflict yielded one 200 and one 401. Replay refusal and successor revocation passed.

The first development release build used an explicit emulator loopback URL, which the existing release-mode safety check rejected on launch. That artifact was superseded by a split ARM64 release with no explicit API override and a separate x64 profile build for the isolated local API.

Final mobile screenshot evidence includes Flutter's widget renderer at 390×844 with the captured SQL-backed seven-point response from the first correction test. A later emulator run with the final profile directly displayed the five-point balance from the same-member attendance test. See [widget analytics](screenshots/final/flutter-analytics-widget-390.png), [device analytics](screenshots/final/flutter-device-analytics.png), [device Home](screenshots/final/flutter-device-home.png), [Web review pending](screenshots/final/web-correction-pending-390.png) and [Web reviewed](screenshots/final/web-correction-reviewed-390.png).

## Older evidence
The archived portfolio upgrade test snapshot (historical local reference), advanced correction report (historical local reference), prior automated test results (historical local reference) and Face benchmark (historical local reference) are retained for historical context.
