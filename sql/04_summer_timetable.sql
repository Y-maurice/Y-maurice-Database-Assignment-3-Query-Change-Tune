
-- 4
DECLARE @NewTermId INT = (SELECT Id 
						  FROM delivery.AcademicTerms
                          WHERE AcademicYear = 2027 AND TermCode = 'SUMMER');   -- Summer 2027 found by code

DECLARE @SourceTermId INT = (SELECT TOP 1 Id FROM delivery.AcademicTerms
                             WHERE StartDate <= CAST(SYSUTCDATETIME() AS date)  -- terms that have already started
                             ORDER BY StartDate DESC);                          -- the latest of them = most recent

INSERT INTO delivery.Sections
       (CourseId, TermId, SectionCode, Capacity, Location, CreatedAtUtc, DeliveryMode, Status)
SELECT  CourseId, @NewTermId, SectionCode, Capacity, Location,
        SYSUTCDATETIME(), DeliveryMode,
        2                                    
FROM delivery.Sections
WHERE TermId = @SourceTermId;

SELECT * FROM delivery.Sections WHERE TermId = @NewTermId;   -- show the new sections