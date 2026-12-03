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


  --11.3
DELETE FROM [identity].Roles
WHERE Code = 'TA';   


-- 11.4 Staging table for payment load
DROP TABLE IF EXISTS dbo.PaymentStaging;
CREATE TABLE dbo.PaymentStaging
(
    Id           INT IDENTITY(1,1) PRIMARY KEY,
    InvoiceId    BIGINT        NOT NULL,
    Amount       DECIMAL(12,2) NOT NULL,
    CurrencyCode CHAR(3)       NOT NULL,
    PaidAtUtc    DATETIME2(0)  NULL
);   

INSERT INTO dbo.PaymentStaging (InvoiceId, Amount, CurrencyCode, PaidAtUtc)
VALUES (1, 1500.00, 'EGP', SYSUTCDATETIME()),
       (2, 2500.00, 'EGP', SYSUTCDATETIME()),
       (3,  800.00, 'EGP', SYSUTCDATETIME());
SELECT * FROM dbo.PaymentStaging;                          -- 3 rows

TRUNCATE TABLE dbo.PaymentStaging;                         -- the fastest way to empty it
SELECT COUNT(*) AS RowsAfterTruncate FROM dbo.PaymentStaging;   -- 0

--11.5
DROP TABLE IF EXISTS dbo.PaymentStaging;
