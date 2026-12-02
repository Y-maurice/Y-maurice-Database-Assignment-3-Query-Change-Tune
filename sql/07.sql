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


--7.2 after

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
