# Security and privacy

Authentication uses signed access JWTs, refresh rotation and password recovery. Authorization is checked by the API, including reviewer scope. User passwords use BCrypt. Flutter stores session material using secure storage.

## Session reliability in the final local source

- The Flutter auth client is created per Riverpod provider. It uses the corresponding refresh client and retries on its own Dio instance.
- Session versioning prevents delayed 401 responses from refreshing, replaying or clearing another login. A late 401 from the same session reuses its already-rotated token. Concurrent refresh calls share one in-flight operation.
- Login, session restoration, refresh persistence and local logout share a serialized mutation queue. The secure repository stores one JSON record and retains backward-compatible reading of the previous four-key layout.
- A refresh transport or parsing error completes the request with an error without deleting the stored session. Navigation to login is scheduled without holding the HTTP request open.
- Actual backend rotation/revocation was re-tested on the fresh database. Flutter concurrency and storage behavior were tested locally. The earlier intermittent Android 401 still requires on-device reproduction.
- A real same-token backend race initially allowed two successful rotations. RefreshTokens.RevokedAt now provides an EF Core optimistic concurrency predicate, and a conflicting refresh returns unauthorized after the losing SaveChanges transaction rolls back. Re-test returned one 200 and one 401, followed by successful replay refusal and successor revocation. No database schema migration was required.

```mermaid
sequenceDiagram
 participant F as Flutter
 participant API
 participant DB as SQL Server
 F->>API: Bearer access token
 API-->>F: 401 if expired
 Note over F: One refresh per active session
 F->>API: Refresh credential
 API->>DB: Validate and rotate
 API-->>F: New session
 F->>F: Persist if session version still matches
 F->>API: Retry protected operation once
```

## Final publication security review

| Finding | Classification | Action before publication |
|---|---|---|
| mobile-app/android/app/google-services.json | Firebase Android client identifiers and API key format | Confirm that owner authorizes the project configuration, verify API restrictions and applicable Firebase Rules/App Check. Replace with the owner's dedicated demo config if needed. |
| Four sample face JSON files below | Encoded facial image and/or biometric embedding data, provenance and consent unknown | Keep private. Obtain consent/provenance or replace with generated, non-biometric test payloads before release. |
| Legacy SQL scripts UniYouth.sql, UniYouth_v2.sql, UniYouth_v3.sql | BCrypt hashes and email-like values | Verify synthetic provenance or redact/replace user records and rotate affected credentials if they are real. |
| 20260323_Seed_Demo_FaceProfiles.sql | Face profile seed with one long hexadecimal literal | Verify biometric template provenance independently. |
| API and Admin appsettings.json | Database connection, JWT key, Admin JWT secret, Google Maps key, mail credentials and APNs private-key path checked as empty defaults | Use local generated .env or approved secret management for runtime. |
| Private-key marker in PushNotificationService.cs | Code for processing PEM delimiters | No complete private-key block matched. |

The official Firebase documentation describes the client configuration identifiers as non-secret. Its API keys route requests to the project and should be appropriately restricted. Client configuration still requires owner approval; Firebase service-account private keys and server credentials remain sensitive. [Android config documentation](https://firebase.google.com/docs/android/google-services-plugin-and-file), [Firebase API key guidance](https://firebase.google.com/docs/projects/api-keys).

The tracked sample files are:
- backend-api/services/face-service/sample-enroll-request.json
- backend-api/services/face-service/sample-liveness-request.json
- backend-api/services/face-service/sample-request-avatar4.json
- backend-api/services/face-service/sample-request.json

The review parsed structure and payload lengths without decoding or viewing the facial images. The original files were retained. Face Docker builds only include requirements and app/main.py; they do not include these sample payloads. The local Docker initializer uses schema-only SQL and generated synthetic accounts.

## Git history and local artifacts

A fresh heuristic scan traversed 1,187 text blobs reachable from all local refs, excluding binary data and one object larger than 3 MB. It found four encoded-face fixture paths, the Firebase key-format path, and four BCrypt-containing paths (three legacy SQL data files and one documentation example in PasswordHelper.cs). No complete PEM private-key block, GitHub token or AWS access-key-format match was detected by those patterns. The scan cannot establish the absence of every sensitive value or cover external refs, archives and every binary.

Run `python docker/check_secret_patterns.py --include-untracked` for the current tree. The final run reviewed 1,123 text files and returned exit 1 for the four inherited encoded biometric fixture paths. The publication-safety job now detects these fixtures explicitly. .gitignore covers local env, backups, signing keys, logs, build outputs and future private fixture/upload directories. Four inherited Python bytecode cache files and the embedded Python archive remain tracked and should be reviewed for publication; existing tracked files and historical blobs remain preserved until authorization.

Final NuGet checks restored both API and Web Admin in an isolated .NET 8 SDK container and ran `dotnet list package --vulnerable --include-transitive`. Both reported zero vulnerable packages in the NuGet source used for that run. This result is limited to NuGet advisory coverage on 20 December 2026.

## Required remediation

1. Confirm the upstream repository and model/asset permission with the rights holder.
2. Confirm or replace the biometric samples and historical SQL user fixtures. Store any permitted private originals outside the public repository under access control.
3. Rotate any actual exposed credential with its issuer and invalidate affected sessions. Review Firebase API restrictions separately from server secrets.
4. After owner approval, remove sensitive files from the intended public tree and create a clean publication history or perform an approved history cleanup. Re-scan the exact refs intended for publication. No history was rewritten during this work.
5. Verify the GitHub-hosted CI and device-level authentication/attendance; use consented biometric samples for positive tests.

See [third-party review](THIRD_PARTY_REVIEW.md) and previous security audit (historical local reference).

## Public release preparation

The updated inventory also identified `backend-api/DatabaseScripts/UniYouth_v4.sql` with BCrypt/email-like material and long hexadecimal values. The old event/QR seed and face-profile seed are excluded. The original runtime `.env`, Firebase Android config, old dumps, four encoded face requests, archive and Python bytecode remain preserved in the source tree or existing history. No values were printed.

The Android client JSON contains two client entries and two API-key-format entries. A package matches the Gradle application ID. No top-level private-key/service-account credential was identified. Ownership, restrictions and console settings cannot be established from the file. The configuration is excluded, with optional push handled by the Flutter initialization path.

The separate clean source snapshot contains no Git history, runtime `.env` or inherited biometric files. The directory scanner checks it without initializing Git. Original tracked paths and history are unaffected by ignore rules. See the [publication checklist](../PUBLICATION_CHECKLIST.md) for scope and required owner actions.
