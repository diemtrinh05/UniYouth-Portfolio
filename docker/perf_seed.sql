SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
IF DB_NAME() <> N'UniYouthPerf'
    THROW 50000, 'Seed targets UniYouthPerf only.', 1;

DECLARE @users int = $(FixtureUsers), @sessions int = $(FixtureSessions);
IF @users NOT IN (100, 1000, 5000) OR @sessions NOT IN (10, 20)
    THROW 50001, 'Invalid fixture dimensions.', 1;

BEGIN TRANSACTION;
IF EXISTS (SELECT 1 FROM dbo.Users WHERE Code LIKE 'PERF-%')
   OR EXISTS (SELECT 1 FROM dbo.Attendances)
    THROW 50002, 'Choose an empty perf lab; the existing rows were preserved.', 1;

DECLARE @n table (n int NOT NULL PRIMARY KEY);
INSERT @n SELECT value FROM GENERATE_SERIES(1, @users);
DECLARE @admin int = (SELECT UserID FROM dbo.Users WHERE Code = 'LOCALADMIN');
DECLARE @demoHash nvarchar(255) = (SELECT PasswordHash FROM dbo.Users WHERE Code = 'LOCALMEMBER');
DECLARE @role int = (SELECT RoleID FROM dbo.Roles WHERE RoleName = 'DoanVien');
DECLARE @institute int = (SELECT TOP (1) InstituteID FROM dbo.Institutes ORDER BY InstituteID);
DECLARE @eventType int = (SELECT TOP (1) TypeID FROM dbo.EventType ORDER BY TypeID);
DECLARE @now datetime = GETDATE();
IF @admin IS NULL OR @demoHash IS NULL OR @role IS NULL OR @institute IS NULL OR @eventType IS NULL
    THROW 50003, 'Run the perf db-init before seeding.', 1;

INSERT dbo.Users (Code, FullName, Email, PasswordHash, Status, CreatedDate)
SELECT CONCAT('PERF-', n), CONCAT(N'Synthetic member ', n), CONCAT('perf-', n, '@uniyouth.invalid'), @demoHash, 1, @now
FROM @n;

INSERT dbo.Units (UnitName, UnitType, InstituteID, Status)
SELECT CONCAT('Synthetic group ', n), N'ChiDoan', @institute, 1 FROM @n WHERE n <= 10;

INSERT dbo.UserRoles (UserID, RoleID)
SELECT UserID, @role FROM dbo.Users WHERE Code LIKE 'PERF-%';

;WITH GroupIds AS (
    SELECT UnitID, ROW_NUMBER() OVER(ORDER BY UnitID) AS groupNumber
    FROM dbo.Units WHERE UnitName LIKE 'Synthetic group %'
)
INSERT dbo.UserUnits (UserID, UnitID, JoinDate, Status)
SELECT u.UserID, g.UnitID, CAST(@now AS date), 1
FROM dbo.Users AS u
JOIN GroupIds AS g ON g.groupNumber = (u.UserID % 10) + 1
WHERE u.Code LIKE 'PERF-%';

INSERT dbo.Events (EventName, StartTime, EndTime, CreatedBy, EventTypeID, InstituteID, Status,
                   RegistrationDeadline, CreatedDate, CurrentParticipants, EnableFaceVerification)
SELECT CONCAT(N'Perf session ', RIGHT(CONCAT('00', n), 2)), DATEADD(day,-n,@now),
       DATEADD(hour,2,DATEADD(day,-n,@now)), @admin, @eventType, @institute, 3,
       DATEADD(day,-n-1,@now), DATEADD(day,-n-2,@now), @users, 0
FROM @n WHERE n <= @sessions;

INSERT dbo.EventQRCodes (EventID, QRToken, ValidFrom, ValidUntil, IsActive, CurrentScans, CreatedBy, CreatedDate)
SELECT EventID, CONCAT('archived-perf-fixture-',EventID), StartTime, EndTime, 0, @users, @admin, CreatedDate
FROM dbo.Events WHERE EventName LIKE 'Perf session %';

INSERT dbo.EventRegistrations (EventID, UserID, RegisterTime, Status, CreatedDate)
SELECT e.EventID, u.UserID, e.RegistrationDeadline, 0, e.CreatedDate
FROM dbo.Events AS e CROSS JOIN dbo.Users AS u
WHERE e.EventName LIKE 'Perf session %' AND u.Code LIKE 'PERF-%';

INSERT dbo.Attendances (EventID, UserID, QRID, CheckInMethod, CheckInTime, IsValid, InvalidReason, CreatedDate)
SELECT e.EventID, r.UserID, q.QRID, 'QR_GPS', DATEADD(second,r.UserID%1800,e.StartTime),
       IIF((r.UserID+e.EventID)%10=0, 0, 1),
       IIF((r.UserID+e.EventID)%10=0, N'Synthetic rejected attendance', NULL), e.StartTime
FROM dbo.EventRegistrations AS r
JOIN dbo.Events AS e ON e.EventID = r.EventID
JOIN dbo.EventQRCodes AS q ON q.EventID = e.EventID AND q.QRToken LIKE 'archived-perf-fixture-%';

INSERT dbo.Notifications (UserID, Title, Content, NotificationTypeID, IsRead, CreatedDate)
SELECT UserID, N'Thông báo thử nghiệm', N'Dữ liệu tổng hợp của phòng kiểm thử.', 7, UserID%2, @now
FROM dbo.Users WHERE Code LIKE 'PERF-%';
COMMIT;

SELECT COUNT_BIG(*) AS SyntheticUsers FROM dbo.Users WHERE Code LIKE 'PERF-%';
SELECT COUNT_BIG(*) AS SyntheticAttendances FROM dbo.Attendances;
SELECT EventID AS BenchmarkEventID FROM dbo.Events WHERE EventName = N'Perf session 01';
