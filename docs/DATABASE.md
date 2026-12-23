# Database
SQL Server 2022 is mapped by EF Core 8 in the API Infrastructure/Data directory. Schema scripts are under backend-api/DatabaseScripts, applied by the local db-init mechanism. The source includes original schema variants and incremental SQL; avoid manually applying every historical script to an existing DB.

```mermaid
erDiagram
 USERS ||--o{ EVENT_REGISTRATIONS : registers
 EVENTS ||--o{ EVENT_REGISTRATIONS : receives
 USERS ||--o{ ATTENDANCES : records
 EVENTS ||--o{ ATTENDANCES : has
 EVENT_TYPES ||--o{ EVENTS : categorizes
 EVENTS ||--o{ EVENT_QR_CODES : issues
 EVENTS ||--o{ EVENT_POINTS : configures
 USERS ||--o{ ACTIVITY_POINTS : earns
 EVENTS ||--o{ ACTIVITY_POINTS : awards
 EVENT_POINTS o|--o{ ACTIVITY_POINTS : configures
 ATTENDANCES ||--o{ ATTENDANCE_CORRECTIONS : reviews
 USERS ||--o{ ATTENDANCE_CORRECTIONS : requests
```

Logical entity names above follow the mapped domain; exact columns and constraints are in UniYouthDbContext.cs and UniYouthDbContext.AttendanceCorrections.cs.

The clean publication review copy retains the schema-only `backend-api/docker/schema-v4.sql`, DbInit and referenced incremental SQL, including attendance corrections. Historical database dumps and face/data seeds are excluded. DbInit generates local demo accounts from runtime configuration. Fresh initialization was exercised on an isolated SQL volume.

| Entity | Important columns |
|---|---|
| User | UserID, Code, FullName, Email, PasswordHash, Status |
| Event | EventID, EventTypeID, StartTime, EndTime, InstituteID, Latitude, Longitude, AllowRadius, EnableFaceVerification |
| EventType | TypeID, TypeName |
| Attendance | AttendanceID, EventID, UserID, IsValid, CheckInTime, face outcome |
| ActivityPoint | PointID, UserID, EventID, EventPointID, Points, PointType, AwardedBy |
| EventRegistration | UserID, EventID and registration state |
| Attendance correction | attendance reference, requested validity, state, decision and audit snapshot |

Filtered unique indexes prevent duplicate attendance awards and multiple active event QR codes. The correction migration is 20261217_Add_AttendanceCorrections.sql. Annual analytics uses one grouped read query with UserID and half-open event-year bounds; it requires no new column or migration. Signed point balances include retained zero awards after invalidation. Performance lab uses its own database and volume. See restore evidence (historical local reference).
