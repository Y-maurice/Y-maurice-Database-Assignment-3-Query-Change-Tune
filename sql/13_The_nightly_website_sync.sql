
DROP TABLE IF EXISTS dbo.WebCourseCatalog;
CREATE TABLE dbo.WebCourseCatalog
(
    CourseId    INT           NOT NULL PRIMARY KEY,
    Code        VARCHAR(30)   NOT NULL,
    Title       NVARCHAR(200) NOT NULL,
    CreditHours DECIMAL(4,2)  NOT NULL,
    IsVisible   BIT           NOT NULL DEFAULT 1       -- hidden, never deleted
);

-- ===== RUN 1: first load
MERGE dbo.WebCourseCatalog AS web
USING academic.Courses AS course                        -- the table itself, no subquery
   ON web.CourseId = course.Id
WHEN MATCHED AND (
        (course.IsActive = 1 AND (web.Code <> course.Code           -- active and something changed
                               OR web.Title <> course.Title
                               OR web.CreditHours <> course.CreditHours
                               OR web.IsVisible = 0))               -- active again: show it
     OR (course.IsActive = 0 AND web.IsVisible = 1))                -- deactivated: hide it
    THEN UPDATE SET Code = course.Code, Title = course.Title,
                    CreditHours = course.CreditHours,
                    IsVisible = course.IsActive                     -- 1 = visible, 0 = hidden
WHEN NOT MATCHED BY TARGET AND course.IsActive = 1                  -- new active course only
    THEN INSERT (CourseId, Code, Title, CreditHours, IsVisible)
         VALUES (course.Id, course.Code, course.Title, course.CreditHours, 1)
WHEN NOT MATCHED BY SOURCE AND web.IsVisible = 1                    -- course row gone entirely: hide
    THEN UPDATE SET IsVisible = 0
OUTPUT $action AS Action,
       COALESCE(inserted.CourseId, deleted.CourseId) AS CourseId,
       deleted.IsVisible AS WasVisible, inserted.IsVisible AS NowVisible;

-- ===== The test: rename one course, deactivate another 
UPDATE academic.Courses SET Title = Title + N' (Renamed)' WHERE Id = 1;  
UPDATE academic.Courses SET IsActive = 0 WHERE Code = 'DSAI-101';         

--  run the same merge  => exactly 2 UPDATE rows (the rename and the hide)


--  RUN 3: run the SAME MERGE once more. => NO rows at all 
