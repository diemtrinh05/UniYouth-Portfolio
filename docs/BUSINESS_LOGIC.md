# Business logic

Event participation relies on event timing, registration conditions and configured attendance methods. Current supported server path uses QR and GPS, with optional face verification. Face-only and GPS-only configurations are not exposed in the current Event entity. AttendanceService and its AttendanceSupport collaborators validate policy, expiry, GPS coordinates and retry conditions.

```mermaid
sequenceDiagram
 participant F as Flutter
 participant A as Attendance API
 participant S as SQL Server
 participant B as Face service
 F->>A: QR token, GPS, optional face
 A->>S: Validate QR, event, user and duplicate policy
 A->>A: Validate radius and requested conditions
 opt Face required
   A->>B: Verification request
   B-->>A: Verification outcome
 end
 A->>S: Persist attendance and applicable award
 A-->>F: Attendance outcome
```

Dynamic QR is managed by EventQRCodeService. The database unique filtered index limits active QR per event. ActivityPointService calculates participant awards, with a uniqueness constraint to guard concurrent repeated awards. GPS computes the distance from the event coordinates; client location trust remains a limitation. The face service uses embeddings and configurable model criteria; it cannot establish real-world identity accuracy without evaluation.

```mermaid
sequenceDiagram
 participant U as Student
 participant A as Correction API
 participant R as Scoped reviewer
 participant DB as SQL
 U->>A: Request change with reason
 A->>DB: Validate ownership / pending uniqueness
 R->>A: Approve closed event or reject
 A->>DB: Review under transaction
 Note over A,DB: Preserve original audit, update existing attendance, reconcile points
 A-->>R: Final decision
 U->>A: Reload requests and points
```

Review rejection preserves attendance and points. Approval requires a closed event and matching original attendance state. It can change existing attendance validity and applies current point rules; revoked point award rows retain zero balance for audit. The final fresh QA integration verified the closed-event guard, competing review decisions, and the point changes from 0 to 7 to 0. See [final tests](TESTING.md) and the earlier correction report (historical local reference).

Annual analytics operates over the existing ledger by event start year and category. All-time summary, attendance history and audit remain separate views of the same underlying records. Official semester point rules remain unspecified.

## QR validation sequence
```mermaid
sequenceDiagram
 participant Student
 participant API as AttendanceController
 participant Precheck as AttendanceCheckInPrecheckService
 participant DB as SQL Server
 Student->>API: Submit scanned QR
 API->>Precheck: Validate token and attendance context
 Precheck->>DB: Read QR, event and existing attendance
 DB-->>Precheck: Active period and event metadata
 Precheck-->>API: Validated context or policy error
```

## GPS validation sequence
```mermaid
sequenceDiagram
 participant Student
 participant API as Attendance service
 participant GPS as AttendanceGpsValidationService
 Student->>API: QR plus latitude/longitude
 API->>GPS: Request coordinates and event radius
 GPS->>GPS: Haversine distance and allowed-radius check
 GPS-->>API: Distance and validity outcome
 API-->>Student: Recorded attendance result or validation error
```

## Face validation sequence
```mermaid
sequenceDiagram
 participant App as Flutter
 participant API as AttendanceService
 participant Bio as AttendanceBiometricService
 participant Client as FaceVerificationClient
 participant Face as Python Face Service
 App->>API: Check-in with optional face and liveness payload
 API->>Bio: Resolve event biometric policy
 Bio->>Client: Verify with selected profile
 Client->>Face: Bounded HTTP request
 Face-->>Client: Model outcome or service failure
 Client-->>Bio: Verification outcome
 Bio-->>API: Validity and audit fields
 API-->>App: Attendance result with face status
```
