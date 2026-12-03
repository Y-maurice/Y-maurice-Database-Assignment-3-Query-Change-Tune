CREATE INDEX IX_Users_Email        ON [identity].Users (Email)        INCLUDE (FirstName, LastName);
CREATE INDEX IX_Users_LastName     ON [identity].Users (LastName)     INCLUDE (FirstName, Email);
CREATE INDEX IX_Users_CreatedAtUtc ON [identity].Users (CreatedAtUtc) INCLUDE (Email);
CREATE INDEX IX_Payments_PaidAtUtc ON finance.Payments (PaidAtUtc) INCLUDE (InvoiceId, Amount);
CREATE INDEX IX_Invoices_Number    ON finance.Invoices (InvoiceNumber);

--7.1 before
SET STATISTICS IO,TIME ON;

SELECT Id, Email
FROM [identity].Users
WHERE YEAR(CreatedAtUtc) = 2026
AND MONTH(CreatedAtUtc) = 3;

SET STATISTICS IO,TIME OFF

--7.1 After

SET STATISTICS IO,TIME ON;

SELECT Id, Email
FROM [identity].Users
WHERE CreatedAtUtc >= '2026-03-01'   -- first moment of March (inclusive)
  AND CreatedAtUtc <  '2026-04-01';  -- first moment of April (exclusive), so 31 March at any time is still included
-- The column is compared as it is, with no function around it.
-- That makes the filter "SARGable": SQL Server can seek straight to the March rows in
-- IX_Users_CreatedAtUtc, because the index is sorted by CreatedAtUtc.
-- The index also includes Email (and Id is the clustered key), so no extra lookup is needed.
-- Same rows as the slow version, but only the March part of the index is read.

SET STATISTICS IO,TIME OFF;


SET STATISTICS IO,TIME ON;

-- 7.2 before 
-- payments of the last 30 days
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE DATEDIFF(DAY, PaidAtUtc,
               SYSUTCDATETIME()) <= 30;

SET STATISTICS IO,TIME OFF;



-- 7.2 AFTER
SET STATISTICS IO,TIME ON;

SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE PaidAtUtc >= DATEADD(DAY, -30, CAST(SYSUTCDATETIME() AS date));
-- The column stays alone on the left, so the filter is SARGable (SQL Server can seek).
-- The calculation moves to the right side, where it is evaluated once, not once per row.
-- CAST(... AS date) cuts "now" to midnight on purpose: DATEDIFF(DAY, ...) counts calendar days,
-- so "<= 30" means "since midnight 30 days ago", and this returns exactly the same rows.
-- There is no upper limit, because the original also matched payments dated in the future
-- (their DATEDIFF is negative, which is <= 30).

SET STATISTICS IO,TIME OFF;


--7.3 before

SET STATISTICS IO,TIME ON;

-- last names starting with "Abd"
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE LEFT(LastName, 3) = N'Abd';

SET STATISTICS IO,TIME OFF;


-- 7.3 after
SET STATISTICS IO,TIME ON;

SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE LastName LIKE N'Abd%';

SET STATISTICS IO,TIME OFF;


-- 7.4 before
SET STATISTICS IO,TIME ON;

SELECT *
FROM operations.AuditLogs
WHERE Id + 1 = 50001;

SET STATISTICS IO,TIME OFF;

-- 7.4 after
SET STATISTICS IO,TIME ON;

SELECT *
FROM operations.AuditLogs
WHERE Id = 50000;

-- instead of calculating Id + 1 for 12 million rows.

SET STATISTICS IO,TIME OFF;

-- 7.5 before 

SET STATISTICS IO,TIME ON;

SELECT Id, TotalAmount, PaidAmount
FROM finance.Invoices
WHERE InvoiceNumber
      = N'LAB-INV-2026-000001';

SET STATISTICS IO,TIME OFF;


-- 7.5 after
SET STATISTICS IO,TIME ON;


SELECT Id, TotalAmount, PaidAmount
FROM finance.Invoices
WHERE InvoiceNumber = 'LAB-INV-2026-000001';
-- No N prefix: the value is now varchar, the same type as the column.
-- With matching types, there is no conversion and the index can be seeked directly.


SET STATISTICS IO,TIME OFF;

--7.6 before
SET STATISTICS IO,TIME ON;

-- login screen
DECLARE @Email NVARCHAR(320) = N'leo.alexander.005@faculty.northbridge.edu';
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE UPPER(Email) = UPPER(@Email);


SET STATISTICS IO,TIME OFF;


-- 7.6 AFTER
SET STATISTICS IO,TIME ON;


DECLARE @Email2 NVARCHAR(320) = N'leo.alexander.005@faculty.northbridge.edu';
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE Email = @Email2;
-- UPPER() on both sides was doing nothing useful, but UPPER(Email) is a function on the column,
-- which forces a scan

SET STATISTICS IO,TIME OFF;



--7.7 before


-- search screen: NULL when the box is empty
DECLARE @LastName NVARCHAR(100) = N'Hassan';
SELECT Id, FirstName, Email
FROM [identity].Users
WHERE (@LastName IS NULL
OR LastName = @LastName);

-- 7.7 AFTER
DECLARE @LastName2 NVARCHAR(100) = N'Hassan';
SELECT Id, FirstName, Email
FROM [identity].Users
WHERE (@LastName2 IS NULL OR LastName = @LastName2)
OPTION (RECOMPILE);
-- One cached plan has to work for every value, including NULL ("show everyone"),
-- so SQL Server builds a generic plan that scans the index and tests the OR for every row.
-- OPTION (RECOMPILE) builds the plan for this execution, when it already knows @LastName = 'Hassan'.
-- It removes the "@LastName IS NULL" branch and seeks on IX_Users_LastName.
-- With NULL it still works: the plan is built for "no filter" and returns everyone.


-- 7.8 before (slow): payments since 1 October, treating a missing date as very old
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE ISNULL(PaidAtUtc, '19000101') >= '2026-10-01';

-- 7.8 AFTER
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE PaidAtUtc >= '2026-10-01';
-- A row with PaidAtUtc = NULL fails this comparison, exactly as a 1900 date failed the original,
-- so the result is identical.
-- The column is now alone, so SQL Server can seek in IX_Payments_PaidAtUtc
-- (it includes InvoiceId and Amount).

