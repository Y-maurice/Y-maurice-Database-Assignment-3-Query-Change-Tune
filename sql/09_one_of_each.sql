 -- NOTE : rebuild the same large table from Task 8 (i dropped it)

-- Same structure as Task 8. It is a HEAP: no primary key, no indexes.
CREATE TABLE #Answers
(
    Id                  bigint    NOT NULL,
    AssessmentAttemptId bigint    NOT NULL,
    QuestionId          bigint    NOT NULL,
    AnsweredAtUtc       datetime2 NOT NULL
);

-- Same 2,000,000 rows as Task 8.
INSERT INTO #Answers (Id, AssessmentAttemptId, QuestionId, AnsweredAtUtc)
SELECT TOP (2000000)
       Id, AssessmentAttemptId, QuestionId, AnsweredAtUtc
FROM   assessment.AttemptAnswers;
GO


/*---------------------------------------------------------------------
 PART A - DISTINCT on a column with NO index
---------------------------------------------------------------------*/

-- QuestionId repeats a lot: 2M rows but only a few thousand different
-- questions (the question bank has about 3,200 rows).
SELECT DISTINCT QuestionId
FROM   #Answers;


/*---------------------------------------------------------------------
 PART B - THE CHEAPER WAY: STREAM AGGREGATE (needs sorted input)
---------------------------------------------------------------------*/

-- The cheaper operator is STREAM AGGREGATE. It was not used in Part A
-- because the data is not sorted. An index on QuestionId stores the
-- values in order, so we create one to show it.
CREATE NONCLUSTERED INDEX IX_Answers_QuestionId
    ON #Answers (QuestionId);
GO

-- same query as Part A.
SELECT DISTINCT QuestionId
FROM   #Answers;
GO

-- Remove the index so Part C starts clean.
DROP INDEX IX_Answers_QuestionId ON #Answers;
GO


/*---------------------------------------------------------------------
 PART C - DISTINCT on a column that is ALREADY UNIQUE
---------------------------------------------------------------------*/

-- C1: Id is unique in the data, but #Answers has no constraint saying so.
SELECT DISTINCT Id
FROM   #Answers;
GO

-- C2: Tell SQL Server that Id is unique by adding a primary key.
ALTER TABLE #Answers
    ADD CONSTRAINT PK_Answers PRIMARY KEY CLUSTERED (Id);
GO

-- same query as C1.
SELECT DISTINCT Id
FROM   #Answers;
GO


DROP TABLE #Answers;
GO