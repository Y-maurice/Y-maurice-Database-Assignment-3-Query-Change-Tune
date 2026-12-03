-- 1.1
SELECT  InvoiceNumber,
        StudentId,
        TotalAmount AS InvoiceAmount,
        PaidAmount,
        TotalAmount - PaidAmount   AS StillOwed,
        DATEDIFF(DAY, DueAtUtc, SYSUTCDATETIME()) AS DaysLate,
        DueAtUtc
INTO    #LateInvoices
FROM    finance.Invoices
WHERE   DueAtUtc < SYSUTCDATETIME()      -- past its due date
  AND   PaidAmount < TotalAmount;        -- not fully paid

SELECT * FROM #LateInvoices;



-- 1.2
SELECT *,
       CASE
         WHEN DueAtUtc < DATEADD(MONTH, -2, SYSUTCDATETIME()) OR StillOwed > 10000 THEN 'Urgent'
         WHEN DueAtUtc < DATEADD(MONTH, -1, SYSUTCDATETIME()) THEN 'Medium'
         ELSE 'Low'
       END AS Priority
FROM #LateInvoices;



-- 1.3
SELECT *,
       CASE
         WHEN DueAtUtc < DATEADD(MONTH, -2, SYSUTCDATETIME()) OR StillOwed > 10000 THEN 'Urgent'
         WHEN DueAtUtc < DATEADD(MONTH, -1, SYSUTCDATETIME()) THEN 'Medium'
         ELSE 'Low'
       END AS Priority
FROM #LateInvoices
ORDER BY CASE
           WHEN DueAtUtc < DATEADD(MONTH, -2, SYSUTCDATETIME()) OR StillOwed > 10000 THEN 1
           WHEN DueAtUtc < DATEADD(MONTH, -1, SYSUTCDATETIME()) THEN 2
           ELSE 3
         END,
         StillOwed DESC;