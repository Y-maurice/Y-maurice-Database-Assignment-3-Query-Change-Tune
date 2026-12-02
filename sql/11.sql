--11.1
UPDATE academic.Courses
SET PassingScore = 65.00
WHERE Code LIKE 'DSAI%'
  AND PassingScore < 65.00;

--11.2
UPDATE delivery.Enrollments
SET FinalGrade = CASE
        WHEN FinalScore >= 90 THEN 'A'
        WHEN FinalScore >= 80 THEN 'B'
        WHEN FinalScore >= 70 THEN 'C'
        WHEN FinalScore >= 60 THEN 'D'
        ELSE 'F'
    END
WHERE FinalScore IS NOT NULL
  AND EnrollmentStatusId = 4; -- status = 4 => completed

