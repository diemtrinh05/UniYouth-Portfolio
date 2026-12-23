SET NOCOUNT ON;
IF DB_NAME() <> N'UniYouthPerf'
    THROW 50020, 'This query check is intended for UniYouthPerf.', 1;

SELECT e.EventID, counts.TotalRegistrations, counts.ValidAttendances, counts.InvalidAttendances,
       COALESCE(CAST(counts.ValidAttendances * 100.0 / NULLIF(counts.TotalRegistrations,0) AS decimal(5,2)),0) AS AttendanceRate
INTO #NewStats
FROM dbo.Events AS e
CROSS APPLY (
    SELECT COUNT(*) AS TotalRegistrations,
        COUNT(CASE WHEN a.IsValid = 1 THEN 1 END) AS ValidAttendances,
        COUNT(CASE WHEN a.IsValid = 0 THEN 1 END) AS InvalidAttendances
    FROM dbo.EventRegistrations er
    LEFT JOIN dbo.Attendances a ON a.EventID=er.EventID AND a.UserID=er.UserID
    WHERE er.EventID=e.EventID AND er.Status=0
) counts;

SELECT EventID, TotalRegistrations, ValidAttendances, InvalidAttendances, ISNULL(AttendanceRate,0) AS AttendanceRate
INTO #ViewStats FROM dbo.vw_EventAttendanceStats;
IF EXISTS (SELECT * FROM #NewStats EXCEPT SELECT * FROM #ViewStats)
    OR EXISTS (SELECT * FROM #ViewStats EXCEPT SELECT * FROM #NewStats)
    THROW 50021, 'Optimized statistics do not equal the original view.', 1;

SELECT COUNT_BIG(*) AS EqualEventSummaries FROM #NewStats;
SELECT TOP (1) EventID, TotalRegistrations, ValidAttendances, InvalidAttendances, AttendanceRate
FROM #NewStats ORDER BY EventID;

DECLARE @eventId int = (SELECT MIN(EventID) FROM dbo.Events);
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
SELECT e.EventID,e.EventName,e.StartTime,e.MaxParticipants,e.Status,s.TotalRegistrations,
       s.ValidAttendances,s.InvalidAttendances,s.AttendanceRate
FROM dbo.vw_EventAttendanceStats s JOIN dbo.Events e ON e.EventID=s.EventID
WHERE s.EventID=@eventId;

SELECT e.EventID,e.EventName,e.StartTime,e.MaxParticipants,e.Status,s.TotalRegistrations,
       s.ValidAttendances,s.InvalidAttendances,
       COALESCE(CAST(s.ValidAttendances * 100.0 / NULLIF(s.TotalRegistrations,0) AS decimal(5,2)),0)
FROM dbo.Events e
CROSS APPLY (
    SELECT COUNT(*) AS TotalRegistrations,
           COUNT(CASE WHEN a.IsValid=1 THEN 1 END) AS ValidAttendances,
           COUNT(CASE WHEN a.IsValid=0 THEN 1 END) AS InvalidAttendances
    FROM dbo.EventRegistrations er
    LEFT JOIN dbo.Attendances a ON a.EventID=er.EventID AND a.UserID=er.UserID
    WHERE er.EventID=e.EventID AND er.Status=0
) s
WHERE e.EventID=@eventId;
SET STATISTICS TIME OFF;
SET STATISTICS IO OFF;

SELECT COUNT(*) AS BlockedRequests FROM sys.dm_exec_requests
WHERE database_id=DB_ID() AND blocking_session_id>0;
