# API
Base URL http://localhost:5160. Authenticated routes require a Bearer access token; identity and privileges are resolved server-side. DTOs and response envelopes are in backend-api/UniYouth.Api/Contracts/DTOs. The actual controller attributes and development Swagger constitute the detailed contract.

| Method / path | Purpose |
|---|---|
| POST /api/auth/login | Credentials → access and refresh session |
| POST /api/auth/refresh | Refresh token → rotated session |
| POST /api/auth/revoke | Revoke refresh session |
| GET /api/auth/health | Health check |
| POST /api/auth/forgot-password, /verify-reset-otp, /reset-password | Recovery workflow |
| GET /api/events, /api/events/{id} | Search/list and detail |
| GET /api/events/admin | Scoped administration |
| POST /api/events; PUT /api/events/{id} | Create/update |
| GET /api/events/{eventId}/registrations | Registrations |
| PUT /api/events/{id}/close; /cancel | Event lifecycle |
| POST /api/attendance/checkin/requirements | Resolve attendance policy |
| POST /api/attendance/checkin | QR/GPS and optional face input → result |
| GET /api/attendance/my-history | Current user's attendance |
| GET /api/attendance/check-status/{eventId} | Current attendance status |
| GET /api/users/me/points | Current user's all-time summary |
| GET /api/users/me/points/history | Paged ledger |
| GET /api/users/me/points/analytics?year=2026 | Annual net totals |
| GET /api/attendance/corrections/mine | Current user's requests |
| GET /api/attendance/corrections | Scoped reviewer queue |
| POST /api/attendance/corrections | Submit an existing attendance correction |
| POST /api/attendance/corrections/{id}/decision | Approve/reject with scoped authorization |

Additional surfaces are implemented in AdminUsersController, DeviceTokensController, EventImagesController, EventPointsController, EventQRCodesController, EventRegistrationsController, EventTypesController, LocationPresetsController, NotificationPreferencesController, NotificationsController, PositionsController, ReportsController, SupportChatController, UnitsController and UsersController. Consult development Swagger for exact routes and DTOs of those surfaces.

## Annual analytics
Optional integer year between 2000 and 2100; defaults to the API server calendar year. The response uses success, message, data. Data contains year, totalPoints (signed integer), months (12 objects with month and points) and categories (categoryId, categoryName, points). Missing months are zero; no records means empty categories and zero total. Invalid year returns 400, missing authorization 401. Aggregation uses event.StartTime and the current point ledger, including signed adjustments and zero reversals. No arbitrary user ID is accepted.

## Controller route inventory

Generated from controller route and method attributes in the current working tree. Authorization and request DTOs remain defined by the corresponding action.

| Method | Route | Controller |
|---|---|---|
| GET | `/api/admin/users` | AdminUsersController.cs |
| GET | `/api/admin/users/{userId:int}` | AdminUsersController.cs |
| PUT | `/api/admin/users/{userId:int}` | AdminUsersController.cs |
| POST | `/api/admin/users` | AdminUsersController.cs |
| PUT | `/api/admin/users/{userId:int}/roles` | AdminUsersController.cs |
| PUT | `/api/admin/users/{userId:int}/status` | AdminUsersController.cs |
| POST | `/api/attendance/checkin` | AttendanceController.cs |
| POST | `/api/attendance/checkin/requirements` | AttendanceController.cs |
| GET | `/api/attendance/my-history` | AttendanceController.cs |
| GET | `/api/attendance/check-status/{eventId:int}` | AttendanceController.cs |
| GET | `/api/attendance/corrections/mine` | AttendanceCorrectionsController.cs |
| GET | `/api/attendance/corrections` | AttendanceCorrectionsController.cs |
| POST | `/api/attendance/corrections` | AttendanceCorrectionsController.cs |
| POST | `/api/attendance/corrections/{id:int}/decision` | AttendanceCorrectionsController.cs |
| POST | `/api/Auth/login` | AuthController.cs |
| POST | `/api/Auth/refresh` | AuthController.cs |
| POST | `/api/Auth/revoke` | AuthController.cs |
| GET | `/api/Auth/health` | AuthController.cs |
| POST | `/api/Auth/forgot-password` | AuthController.cs |
| POST | `/api/Auth/verify-reset-otp` | AuthController.cs |
| POST | `/api/Auth/reset-password` | AuthController.cs |
| POST | `/api/device-tokens` | DeviceTokensController.cs |
| DELETE | `/api/device-tokens` | DeviceTokensController.cs |
| POST | `/api/events/{eventId}/images` | EventImagesController.cs |
| GET | `/api/events/{eventId}/images` | EventImagesController.cs |
| DELETE | `/api/events/images/{imageId}` | EventImagesController.cs |
| PUT | `/api/events/images/{imageId}/order` | EventImagesController.cs |
| PUT | `/api/events/images/{imageId:int}` | EventImagesController.cs |
| GET | `/api/events/{eventId}/points` | EventPointsController.cs |
| POST | `/api/events/{eventId}/points` | EventPointsController.cs |
| PUT | `/api/events/points/{eventPointId}` | EventPointsController.cs |
| DELETE | `/api/events/points/{eventPointId}` | EventPointsController.cs |
| POST | `/api/events/{eventId:int}/qrcode` | EventQRCodesController.cs |
| GET | `/api/events/{eventId:int}/qrcode` | EventQRCodesController.cs |
| PUT | `/api/events/qrcode/{qrId:int}/deactivate` | EventQRCodesController.cs |
| GET | `/api/events/qrcode/{qrId:int}` | EventQRCodesController.cs |
| POST | `/api/events/{eventId:int}/register` | EventRegistrationsController.cs |
| DELETE | `/api/events/{eventId:int}/register` | EventRegistrationsController.cs |
| GET | `/api/events/{eventId:int}/my-registration` | EventRegistrationsController.cs |
| GET | `/api/Events` | EventsController.cs |
| GET | `/api/Events/admin` | EventsController.cs |
| GET | `/api/Events/{id}` | EventsController.cs |
| POST | `/api/Events` | EventsController.cs |
| PUT | `/api/Events/{id}` | EventsController.cs |
| GET | `/api/Events/{eventId:int}/registrations` | EventsController.cs |
| PUT | `/api/Events/{id:int}/close` | EventsController.cs |
| PUT | `/api/Events/{id:int}/cancel` | EventsController.cs |
| GET | `/api/event-types` | EventTypesController.cs |
| POST | `/api/event-types` | EventTypesController.cs |
| PUT | `/api/event-types/{typeId:int}` | EventTypesController.cs |
| DELETE | `/api/event-types/{typeId:int}` | EventTypesController.cs |
| GET | `/api/admin/location-presets` | LocationPresetsController.cs |
| GET | `/api/admin/location-presets/{id:int}` | LocationPresetsController.cs |
| POST | `/api/admin/location-presets` | LocationPresetsController.cs |
| PUT | `/api/admin/location-presets/{id:int}` | LocationPresetsController.cs |
| DELETE | `/api/admin/location-presets/{id:int}` | LocationPresetsController.cs |
| GET | `/api/notification-preferences` | NotificationPreferencesController.cs |
| PUT | `/api/notification-preferences/{notificationTypeId:int}` | NotificationPreferencesController.cs |
| GET | `/api/notifications` | NotificationsController.cs |
| PUT | `/api/notifications/{id}/read` | NotificationsController.cs |
| PUT | `/api/notifications/read-all` | NotificationsController.cs |
| GET | `/api/notifications/unread-count` | NotificationsController.cs |
| GET | `/api/users/me/points` | PointsController.cs |
| GET | `/api/users/me/points/analytics` | PointsController.cs |
| GET | `/api/users/me/points/history` | PointsController.cs |
| GET | `/api/positions` | PositionsController.cs |
| GET | `/api/events/{eventId:int}/attendance-stats` | ReportsController.cs |
| GET | `/api/events/{eventId:int}/attendances` | ReportsController.cs |
| GET | `/api/events/all/attendance-stats` | ReportsController.cs |
| GET | `/api/events/notification-observability` | ReportsController.cs |
| GET | `/api/events/biometric-telemetry` | ReportsController.cs |
| POST | `/api/support-chat/conversations` | SupportChatController.cs |
| GET | `/api/support-chat/conversations/my` | SupportChatController.cs |
| GET | `/api/support-chat/conversations` | SupportChatController.cs |
| GET | `/api/support-chat/conversations/{conversationId:int}` | SupportChatController.cs |
| GET | `/api/support-chat/conversations/{conversationId:int}/messages` | SupportChatController.cs |
| POST | `/api/support-chat/conversations/{conversationId:int}/messages` | SupportChatController.cs |
| POST | `/api/support-chat/conversations/{conversationId:int}/attachments` | SupportChatController.cs |
| GET | `/api/support-chat/conversations/{conversationId:int}/messages/{messageId:int}/attachment` | SupportChatController.cs |
| POST | `/api/support-chat/conversations/{conversationId:int}/read` | SupportChatController.cs |
| PUT | `/api/support-chat/conversations/{conversationId:int}/assign` | SupportChatController.cs |
| PUT | `/api/support-chat/conversations/{conversationId:int}/status` | SupportChatController.cs |
| GET | `/api/units` | UnitsController.cs |
| GET | `/api/Users/me` | UsersController.cs |
| PUT | `/api/Users/me` | UsersController.cs |
| POST | `/api/Users/change-password` | UsersController.cs |
| GET | `/api/Users/me/token-info` | UsersController.cs |
| POST | `/api/Users/me/avatar` | UsersController.cs |
| POST | `/api/Users/me/face-profile/re-auth-otp` | UsersController.cs |
| POST | `/api/Users/me/face-profile` | UsersController.cs |
| DELETE | `/api/Users/me/avatar` | UsersController.cs |
## Example requests and responses (synthetic IDs and placeholders)

Development Swagger is served at the API root and its JSON at /swagger/v1/swagger.json. The Bearer scheme applies to actions carrying authorization metadata. Login, recovery and health are accessible according to their actual action metadata.

Login request POST /api/auth/login:
```json
{"code":"LOCALMEMBER","password":"<your-local-demo-password>"}
```
Successful data contains a signed access token, expiration, refresh token and user/session fields. Values must come from your local instance.

QR/GPS attendance POST /api/attendance/checkin:
```json
{"qrToken":"<active-demo-qr-token>","latitude":10.0,"longitude":106.0}
```
The actual event coordinates and a valid token are required. For an event with face enabled, the optional image/liveness fields become policy-dependent requirements. A processed request returns 200 with data containing attendanceID, isValid, invalidReason, distance and pointsAwarded. An invalid recorded attendance may still return HTTP 200, with isValid=false.

Submit correction POST /api/attendance/corrections:
```json
{"attendanceId":123,"requestedValidity":true,"reason":"Synthetic demonstration request"}
```
Example shape on 201:
```json
{"success":true,"data":{"id":456}}
```
Review POST /api/attendance/corrections/456/decision:
```json
{"approve":true,"response":"Verified against demonstration record"}
```
Real IDs are resolved from the authorized student or reviewer queue. A duplicate pending request or already-decided correction may return 409. A missing scoped record returns 404; missing reviewer scope returns 403.

Annual personal analytics GET /api/users/me/points/analytics?year=2026 returns a response with this data shape (monthly array abbreviated here):
```json
{"success":true,"message":"Lấy thống kê điểm thành công","data":{"year":2026,"totalPoints":8,"months":[{"month":11,"points":-4},{"month":12,"points":12}],"categories":[{"categoryId":1,"categoryName":"Demo activity","points":8}]}}
```
The actual API returns all twelve calendar months. The example identifiers are illustrative.
