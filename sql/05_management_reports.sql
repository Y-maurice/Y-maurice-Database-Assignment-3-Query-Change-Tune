-- 5.1

SELECT Code AS [Course Code],
	   Title,
	   CreditHours AS [Course Credit Hours]

FROM academic.courses
ORDER BY CreditHours DESC , Title 

-- 5.2

SELECT TOP 5 StudentNumber, UserId
FROM [identity].StudentProfiles
ORDER BY NEWID();

-- 5.3

SELECT Id, Email
FROM [identity].Users
WHERE Email LIKE ' %'     -- starts with a space
   OR Email LIKE '% ';    -- ends with a space



--5.4

SELECT Id, Email
FROM [identity].Users
WHERE Email <> LOWER(Email) COLLATE Latin1_General_CS_AS;

-- COLLATE Latine1_General_CS_AS => forces a case-sensitive comparison

-- 5.5

SELECT id, Email 
FROM [identity].Users
WHERE Email LIKE '@%' OR Email LIKE '%@' OR Email NOT LIKE '%@%'

--5.6

SELECT DISTINCT SUBSTRING(Email,CHARINDEX('@',Email) +1, LEN(Email)) AS [Email providers]
FROM [identity].Users
WHERE Email LIKE '%@%' -- to gurantee the selected emails contain @
ORDER BY [Email providers]

--5.7

-- NOTE : i found that column LastLoginAtUtc in users table , all NULL
SELECT Id, Email, LastLoginAtUtc
FROM [identity].Users
ORDER BY CASE WHEN LastLoginAtUtc IS NULL THEN 1 ELSE 0 END,   -- never-logged-in users last
         LastLoginAtUtc DESC;    
		 

-- 5.8
SELECT Id, InvoiceId, Amount, PaidAtUtc
FROM finance.Payments
WHERE PaidAtUtc >= '2026-10-01'
  AND PaidAtUtc <  '2026-11-01'     
ORDER BY PaidAtUtc DESC;
-- Data does not contain any payment made on 31 oct :)

--5.9

SELECT
    ID,
    PaidATUtc AT TIME ZONE 'UTC'
               AT TIME ZONE 'Egypt Standard Time' AS [payment at Cairo time]
FROM finance.Payments
WHERE CAST(
		PaidATUtc AT TIME ZONE 'UTC'
				  AT TIME ZONE 'Egypt Standard Time' AS TIME
) >= '00:00:00'
AND CAST(
		PaidATUtc AT TIME ZONE 'UTC'
				  AT TIME ZONE 'Egypt Standard Time' AS TIME
) < '05:00:00'


--5.10

SELECT id,Topic,SessionDate 
FROM attendance.AttendanceSessions
WHERE DATENAME(WEEKDAY,SessionDate) = 'Friday';


--5.11
-- egyptian users phone numbers

SELECT Id, PhoneNumber
FROM [identity].Users
WHERE REPLACE(REPLACE(PhoneNumber, ' ', ''), '-', '') LIKE '01[0125]'    + REPLICATE('[0-9]', 8)  -- regular
   OR REPLACE(REPLACE(PhoneNumber, ' ', ''), '-', '') LIKE '+201[0125]'  + REPLICATE('[0-9]', 8)  -- to handle numbers starting with +20
   OR REPLACE(REPLACE(PhoneNumber, ' ', ''), '-', '') LIKE '00201[0125]' + REPLICATE('[0-9]', 8); -- to handle numbers starting with 00

--5.12

SELECT Id,
       CASE WHEN LEN(PhoneNumber) > 5
            THEN LEFT(PhoneNumber, 3) + REPLICATE('*', LEN(PhoneNumber) - 5) + RIGHT(PhoneNumber, 2)
            ELSE REPLICATE('*', LEN(PhoneNumber))
       END AS MaskedPhone
FROM [identity].Users
WHERE PhoneNumber IS NOT NULL;

--5.13

SELECT InvoiceNumber,
       TRY_CAST(RIGHT(InvoiceNumber, CHARINDEX('-', REVERSE(InvoiceNumber)) - 1) AS INT) AS RunningNumber
FROM finance.Invoices
WHERE InvoiceNumber LIKE '%-[0-9]%'
-- ORDER BY RunningNumber
-- NOTE: requirement says that the running number is the part after the last dash, but
-- there is some invoice numbers have characters between the last - and the numbers 

-- 5.14
SELECT Id, Title,
       CASE WHEN EstimatedMinutes IS NULL THEN 'Not set'
            ELSE CONCAT(EstimatedMinutes / 60, ' h ', EstimatedMinutes % 60, ' min')
       END AS LessonLength
FROM content.Lessons;

--5.15
SELECT id,title, body
FROM communication.Announcements
WHERE body LIKE '%[%]%'

-- 5.16
SELECT TOP (5) WITH TIES Id, InvoiceNumber, TotalAmount
FROM finance.Invoices
ORDER BY TotalAmount DESC;

--5.17
SELECT TOP (10) PERCENT *
FROM finance.Payments
ORDER BY Amount DESC

-- 5.18
SELECT Id, CourseId, TermId, SectionCode, Location
FROM delivery.Sections
WHERE Location <> N'Hall A'
   OR Location IS NULL;

--5.19
SELECT Id, InvoiceNumber,
       TotalAmount - PaidAmount AS AmountOwed,
       CASE WHEN PaidAmount = 0 THEN 'Not paid' ELSE 'Partially paid' END AS PaymentState,
       CASE WHEN DueAtUtc < SYSUTCDATETIME() THEN 'Overdue' ELSE 'Not overdue' END AS OverdueState,
       CAST(PaidAmount * 100.0 / NULLIF(TotalAmount, 0) AS decimal(5,1)) AS PaidPercent
FROM finance.Invoices
WHERE PaidAmount < TotalAmount
ORDER BY AmountOwed DESC;


--5.20

DECLARE @PageNumber INT = 3;
DECLARE @PageSize INT = 20;

SELECT 
	Id,
	FirstName,
	LastName
FROM [identity].Users
ORDER BY CreatedAtUtc DESC, Id DESC --with id since the ceatedAtUtc have duplicates , so new result each time
OFFSET ((@PageNumber-1) * @PageSize) ROWS
FETCH NEXT @PageSize ROWS ONLY

--5.21
--keyset pagination
DECLARE @LastId BIGINT = 100 

SELECT
	  TOP(50) *
FROM operations.AuditLogs
WHERE Id > @LastId
ORDER BY Id

--5.22

SELECT TOP (10) Id, InvoiceId, Amount, PaidAtUtc
FROM finance.Payments
ORDER BY PaidAtUtc DESC, Id DESC;

