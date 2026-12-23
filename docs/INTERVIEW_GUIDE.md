# Interview guide
| Question | Answer grounded in the source |
|---|---|
| Why the architecture? | API centralizes rules, with MVC and Flutter clients; Face Service has a separate Python runtime. See Program.cs and Application/Services. |
| Why SQL Server? | Relational constraints, transactions, indexes and grouped queries fit event-registration-attendance relationships. See UniYouthDbContext and DatabaseScripts. |
| How does JWT work? | AuthController/AuthService issue a signed access token; API middleware verifies it; RefreshTokens persist refresh lifecycle. |
| Authentication vs authorization? | Token establishes identity; policies and user/unit scope determine access. See AttendanceCorrectionsController. |
| How does Flutter prevent concurrent refresh and stale-session replays? | AuthInterceptor tags requests with a session version, shares refresh in flight and can reuse a rotated access token for a late 401. AuthSessionLifecycleRepository checks session version before storing a refresh result; InMemoryAuthTokenProvider serializes local session mutations. SecureAuthSessionRepository supports the old four-key storage format and persists the current combination in one secure record. |
| How are duplicate awards prevented? | ActivityPointService checks existing attendance awards; 20260202_Add_UQ_ActivityPoints_Attendance_EventID_UserID.sql provides the final unique constraint. |
| Two concurrent requests? | Application checks alone can race. Database uniqueness and transactions protect persisted state; correction decisions are tested with concurrent attempts. See AttendanceService, AttendancePointsSyncService, correction controller and correction report. |
| Transactions? | Check-in and approved correction coordinate attendance with applicable point writes; check the relevant transaction blocks and failure handling in source. |
| Face embedding? | A numerical representation produced by a model; DeepFace/ArcFace comparison returns a match/distance outcome. See FaceVerificationClient and face-service/app/main.py. Accuracy requires a measured positive/negative cohort. |
| GPS verification? | AttendanceGpsValidationService computes distance between event coordinates and request location, applies radius and rejects invalid input. |
| Dynamic QR? | EventQRCodeService manages active codes, expiration and the active-code uniqueness index. AttendanceService validates the token before recording. |
| Communication? | MVC uses typed/named .NET HttpClient services registered in web-admin/UniYouth.Admin/Program.cs, while Flutter uses Dio, remote data sources and Riverpod providers. REST contracts are defined by controllers and DTOs. |
| Docker network? | Compose DNS resolves services by name; host loopback mappings expose API/Admin; persistent volumes hold SQL/upload/model data. |
| Performance? | The 100k-row local lab recorded a p95 improvement in a 50-worker comparison; the mixed 100-worker case still exceeded 2s. Describe conditions in PERFORMANCE.md. |
| Design patterns? | DI for services/context, DTO for contract boundary, repository and use-case layers in Flutter, MVC separation on Web. |
| Analytics? | ActivityPointService groups by event month/type with a user predicate and half-open year bounds. Flutter displays signed values. Official semester rules need clarification. |
| Limitations and scaling? | Validate face accuracy/liveness, monitor SQL plans, capacity, refresh-token behavior and deployment security; scale API/face independently after measuring contention. |
