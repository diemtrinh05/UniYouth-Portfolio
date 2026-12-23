SET NOCOUNT ON;
IF DB_NAME() <> N'master' OR DB_ID(N'UniYouthPerf') IS NULL
    THROW 50010, 'This drill requires the isolated UniYouthPerf database.', 1;
IF DB_ID(N'UniYouthPerfRestore') IS NOT NULL
    THROW 50011, 'Restore destination already exists. It was preserved.', 1;

DECLARE @sourceId int = DB_ID(N'UniYouthPerf');
IF (SELECT COUNT(*) FROM sys.master_files WHERE database_id=@sourceId) <> 2
    THROW 50012, 'This drill expects one data file and one transaction log.', 1;
DECLARE @data sysname = (SELECT name FROM sys.master_files WHERE database_id=@sourceId AND type=0);
DECLARE @log sysname = (SELECT name FROM sys.master_files WHERE database_id=@sourceId AND type=1);
DECLARE @backup nvarchar(260) = CONCAT(N'/var/opt/mssql/data/uniyouth-perf-', CONVERT(nvarchar(36), NEWID()), '.bak');
DECLARE @started datetime2(3) = SYSUTCDATETIME();
BACKUP DATABASE [UniYouthPerf] TO DISK=@backup WITH COPY_ONLY, CHECKSUM, COMPRESSION;
SELECT DATEDIFF_BIG(millisecond,@started,SYSUTCDATETIME()) AS BackupMilliseconds;
RESTORE VERIFYONLY FROM DISK=@backup WITH CHECKSUM;

SET @started = SYSUTCDATETIME();
RESTORE DATABASE [UniYouthPerfRestore] FROM DISK=@backup WITH CHECKSUM,
    MOVE @data TO '/var/opt/mssql/data/UniYouthPerfRestore.mdf',
    MOVE @log TO '/var/opt/mssql/data/UniYouthPerfRestore_log.ldf', RECOVERY;
SELECT DATEDIFF_BIG(millisecond,@started,SYSUTCDATETIME()) AS RestoreMilliseconds;
DBCC CHECKDB (N'UniYouthPerfRestore') WITH PHYSICAL_ONLY, NO_INFOMSGS;

IF (SELECT COUNT(*) FROM UniYouthPerf.sys.tables) <> (SELECT COUNT(*) FROM UniYouthPerfRestore.sys.tables)
    OR (SELECT COUNT(*) FROM UniYouthPerf.dbo.Users) <> (SELECT COUNT(*) FROM UniYouthPerfRestore.dbo.Users)
    OR (SELECT COUNT(*) FROM UniYouthPerf.dbo.EventRegistrations) <> (SELECT COUNT(*) FROM UniYouthPerfRestore.dbo.EventRegistrations)
    OR (SELECT COUNT(*) FROM UniYouthPerf.dbo.Attendances) <> (SELECT COUNT(*) FROM UniYouthPerfRestore.dbo.Attendances)
    OR EXISTS (SELECT EventID, TotalRegistrations, ValidAttendances, InvalidAttendances FROM UniYouthPerf.dbo.vw_EventAttendanceStats
               EXCEPT SELECT EventID, TotalRegistrations, ValidAttendances, InvalidAttendances FROM UniYouthPerfRestore.dbo.vw_EventAttendanceStats)
    OR EXISTS (SELECT EventID, TotalRegistrations, ValidAttendances, InvalidAttendances FROM UniYouthPerfRestore.dbo.vw_EventAttendanceStats
               EXCEPT SELECT EventID, TotalRegistrations, ValidAttendances, InvalidAttendances FROM UniYouthPerf.dbo.vw_EventAttendanceStats)
    THROW 50013, 'Restored schema or attendance figures did not match the source.', 1;

SELECT DB_NAME(database_id) AS RestoredDatabase, state_desc
FROM sys.databases WHERE database_id=DB_ID(N'UniYouthPerfRestore');
SELECT COUNT_BIG(*) AS RestoredAttendanceRows FROM UniYouthPerfRestore.dbo.Attendances;
