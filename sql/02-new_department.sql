-- 2.1
INSERT INTO academic.Departments (Code, Name)
VALUES ('DSAI', N'Data Science & Artificial Intelligence');

DECLARE @DeptId INT = SCOPE_IDENTITY();   -- the id that was just generated to insert it in 2.2

SELECT * FROM academic.Departments WHERE Id = @DeptId;   

-- 2.2


INSERT INTO academic.Courses(DepartmentId,Title, Code,CreditHours,PassingScore)
VALUES(@DeptId,N'Introduction to Data Analysis','DSAI-101',3,60)


-- 2.3

-- Select * from delivery.AcademicTerms

INSERT INTO delivery.AcademicTerms(AcademicYear, TermCode, Name, StartDate, EndDate,RegistrationStartDate, RegistrationEndDate, Status)
VALUES (2027, 'SUMMER', N'Summer 2027','20270615', '20270831','20270501', '20270610',1);                             

-- 2.4
-- select * from communication.Announcements

DECLARE @AuthorId BIGINT =
    (SELECT TOP 1 CreatedByUserId FROM communication.Announcements ORDER BY Id DESC);

INSERT INTO communication.Announcements
       (SectionId, Title, Body, PublishedAtUtc, CreatedByUserId, Status)
VALUES (NULL,N'Summer 2027 registration opens on 1 May', N'Registration for the Summer 2027 term opens on 1 May 2027.',SYSUTCDATETIME(), @AuthorId,1);                                -- <-- copy the Status that means "published"

-- 2.5
select * from [identity].Roles
INSERT INTO [identity].Roles (Code, Name, Description)
VALUES ('TA', N'Teaching Assistant', N'Assists instructors with sections');