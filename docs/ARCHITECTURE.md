# Architecture
The solution is a modular monolith plus an independent Python biometric service. ASP.NET Core controllers accept JSON/API DTOs; application services coordinate workflows; EF Core persists SQL entities. MVC Admin calls the same API; Flutter uses repositories, use cases, Riverpod and Dio.

```mermaid
flowchart TD
  F[Flutter presentation] --> U[Use cases / repositories]
  U --> D[Dio interceptors / REST]
  Browser[Admin browser] --> W[MVC views / controllers]
  W --> H[Typed and named .NET HttpClient services]
  D --> C[API controllers]
  H --> C
  C --> S[Application services]
  S --> E[EF Core DbContext]
  E --> Q[(SQL Server)]
  S --> P[Face verification client]
  P --> M[FastAPI / DeepFace]
  S --> N[Notification / support dispatch]
```

| Component | Source |
|---|---|
| Composition and middleware | backend-api/UniYouth.Api/Program.cs |
| Business logic | Application/Services/AttendanceService.cs, EventRegistrationService.cs, ActivityPointService.cs |
| Persistence | Infrastructure/Data/UniYouthDbContext.cs and partial files |
| Transport contracts | Contracts/DTOs; Controllers |
| Flutter dependency graph | mobile-app/lib/presentation/app/providers |
| Web Admin | web-admin/UniYouth.Admin/Controllers, Views, Services; HTTP clients registered in Program.cs |
| Face | backend-api/services/face-service/app/main.py |

```mermaid
flowchart LR
  Student --> Browse[Browse / register]
  Student --> CheckIn[Check in]
  Student --> Points[History / analytics]
  Student --> Request[Request correction]
  Manager --> Manage[Manage events / participants]
  Manager --> Review[Review scoped corrections]
  Manager --> Monitor[Monitor attendance / export]
```

```mermaid
flowchart LR
  Host[Docker Desktop host] --> Web[Web Admin]
  Host --> API[API]
  Web --> API
  API --> SQL[SQL Server]
  Init[db-init] --> SQL
  SQL --> DBVolume[(SQL data volume)]
  API --> Face[Face Service HTTP API]
  Face --> Models[(Model cache volume)]
  API --> Upload[(Upload volumes)]
```

SQL Server remains the transactional authority. Face is a bounded HTTP dependency; notification and support facilities share API infrastructure. The local stack does not introduce a distributed message broker. Shared failure handling, dependency injection, small DTOs and focused attendance support classes support maintenance. Additional service extraction should be justified by measured load or ownership boundaries.
