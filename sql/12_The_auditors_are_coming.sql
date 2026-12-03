
-- 12.1 Pass mark history, written in the SAME statement as the change
IF OBJECT_ID('dbo.PassMarkHistory') IS NULL
CREATE TABLE dbo.PassMarkHistory
(
    HistoryId       BIGINT IDENTITY(1,1) PRIMARY KEY,
    CourseId        INT          NOT NULL,
    OldPassingScore DECIMAL(5,2) NOT NULL,
    NewPassingScore DECIMAL(5,2) NOT NULL,
    ChangedAtUtc    DATETIME2(0) NOT NULL,
    ChangedBy       SYSNAME      NOT NULL
);

UPDATE academic.Courses
SET PassingScore = 70                                   -- the new mark
OUTPUT deleted.Id,                                      -- OUTPUT sees the old row (deleted) and the new row (inserted)
       deleted.PassingScore,
       inserted.PassingScore,
       SYSUTCDATETIME(),                                -- when
       SUSER_SNAME()                                    -- by whom (the login)
INTO dbo.PassMarkHistory (CourseId, OldPassingScore, NewPassingScore, ChangedAtUtc, ChangedBy)
WHERE DepartmentId = 1                                  -- one department's courses
  AND PassingScore <> 70;                               -- skip rows that would not change, so history has no fake entries

SELECT * FROM dbo.PassMarkHistory;                      

-- 12.2 Remove announcements expired more than 6 months ago
CREATE TABLE dbo.AnnouncementsArchive
(
    Id              BIGINT        NOT NULL,             
    SectionId       BIGINT        NULL,
    Title           NVARCHAR(200) NOT NULL,
    Body            NVARCHAR(MAX) NOT NULL,
    PublishedAtUtc  DATETIME2(0)  NULL,
    ExpiresAtUtc    DATETIME2(0)  NULL,
    CreatedByUserId BIGINT        NOT NULL,
    CreatedAtUtc    DATETIME2(0)  NOT NULL,
    UpdatedAtUtc    DATETIME2(0)  NOT NULL,
    Status          TINYINT       NOT NULL,
    ArchivedAtUtc   DATETIME2(0)  NOT NULL DEFAULT SYSUTCDATETIME()
);

DELETE FROM communication.Announcements
OUTPUT deleted.Id, deleted.SectionId, deleted.Title, deleted.Body, deleted.PublishedAtUtc,
       deleted.ExpiresAtUtc, deleted.CreatedByUserId, deleted.CreatedAtUtc, deleted.UpdatedAtUtc, deleted.Status
INTO dbo.AnnouncementsArchive
     (Id, SectionId, Title, Body, PublishedAtUtc, ExpiresAtUtc, CreatedByUserId, CreatedAtUtc, UpdatedAtUtc, Status)
WHERE ExpiresAtUtc < DATEADD(MONTH, -6, SYSUTCDATETIME());   

SELECT COUNT(*) AS ArchivedRows FROM dbo.AnnouncementsArchive;   
SELECT * FROM dbo.AnnouncementsArchive

DROP TABLE IF EXISTS dbo.PassMarkHistory;  
DROP TABLE IF EXISTS dbo.AnnouncementsArchive;   

