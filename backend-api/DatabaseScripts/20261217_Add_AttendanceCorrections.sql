SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;

IF OBJECT_ID(N'dbo.AttendanceCorrections', N'U') IS NULL
BEGIN
    BEGIN TRANSACTION;
    CREATE TABLE dbo.AttendanceCorrections (
        Id int IDENTITY PRIMARY KEY,
        AttendanceId int NOT NULL REFERENCES dbo.Attendances(AttendanceID),
        RequesterId int NOT NULL REFERENCES dbo.Users(UserID),
        RequestedValidity bit NOT NULL,
        OriginalValidity bit NULL,
        OriginalInvalidReason nvarchar(255) NULL,
        Reason nvarchar(500) NOT NULL,
        Status tinyint NOT NULL CHECK (Status IN (0,1,2)),
        CreatedAt datetime2(3) NOT NULL,
        ReviewerId int NULL REFERENCES dbo.Users(UserID),
        ReviewedAt datetime2(3) NULL,
        Response nvarchar(500) NULL,
        PreviousPoints int NULL,
        UpdatedPoints int NULL,
        CONSTRAINT CK_AttendanceCorrections_Review CHECK (
            (Status = 0 AND ReviewerId IS NULL AND ReviewedAt IS NULL) OR
            (Status IN (1,2) AND ReviewerId IS NOT NULL AND ReviewedAt IS NOT NULL AND Response IS NOT NULL)
        )
    );
    CREATE UNIQUE INDEX UX_AttendanceCorrections_Pending
        ON dbo.AttendanceCorrections(AttendanceId) WHERE Status = 0;
    CREATE INDEX IX_AttendanceCorrections_Requester_Id
        ON dbo.AttendanceCorrections(RequesterId, Id DESC);
    CREATE INDEX IX_AttendanceCorrections_Status_Id
        ON dbo.AttendanceCorrections(Status, Id DESC);
    COMMIT;
END;
