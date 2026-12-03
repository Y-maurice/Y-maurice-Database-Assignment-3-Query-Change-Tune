--3.1
CREATE SEQUENCE finance.InvoiceNumberSeq
    AS BIGINT
    START WITH 1
    INCREMENT BY 1;



-- 3.2
DECLARE @StudentId BIGINT = (SELECT TOP 1 Id FROM [identity].StudentProfiles);  -- existing student (id 1)
DECLARE @TermId    INT    = (SELECT TOP 1 Id FROM delivery.AcademicTerms ORDER BY StartDate DESC);  -- newest term (id 12)
DECLARE @Status    TINYINT = 2;   -- i assume status = 2 is "issued, unpaid" status
DECLARE @n         BIGINT = NEXT VALUE FOR finance.InvoiceNumberSeq;  -- take ONE number and reuse it

INSERT INTO finance.Invoices
       (InvoiceNumber, StudentId, TermId, CurrencyCode,
        IssuedAtUtc, DueAtUtc, TotalAmount, PaidAmount, CreatedAtUtc, Status)
VALUES ('LAB-INV-' + CAST(YEAR(SYSUTCDATETIME()) AS varchar(4)) + '-' + FORMAT(@n, 'D6'),@StudentId, @TermId,'EGP',                                
    SYSUTCDATETIME(),                      -- issued now
    DATEADD(DAY, 30, SYSUTCDATETIME()),    -- due in 30 days
    4500,                                  -- total
    0,                                     -- nothing paid yet
    SYSUTCDATETIME(),                      -- created now
    @Status);

SELECT * FROM finance.Invoices WHERE Id = SCOPE_IDENTITY();  


-- 3.3
BEGIN TRANSACTION;                                          -- start a transaction we will cancel
    DECLARE @taken BIGINT = NEXT VALUE FOR finance.InvoiceNumberSeq;   -- take a number inside it
ROLLBACK TRANSACTION;                                       -- cancel the transaction

DECLARE @after BIGINT = NEXT VALUE FOR finance.InvoiceNumberSeq;       -- take the next number

SELECT @taken AS TakenInsideTransaction,
       @after AS NextNumberAfterRollback;                   -- expect @after = @taken + 1