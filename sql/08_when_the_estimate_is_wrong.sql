/*---------------------------------------------------------------------
THE PROBLEM (reproduce the spill)
---------------------------------------------------------------------*/

-- A table variable is used because it has NO statistics.
-- Without stats, SQL Server can only guess how many rows it holds
DECLARE @Answers TABLE
(
    Id                  bigint    NOT NULL,
    AssessmentAttemptId bigint    NOT NULL,
    QuestionId          bigint    NOT NULL,
    AnsweredAtUtc       datetime2 NOT NULL
);

-- Load 2 million rows (the REAL row count).
INSERT INTO @Answers (Id, AssessmentAttemptId, QuestionId, AnsweredAtUtc)
SELECT TOP (2000000)
       Id, AssessmentAttemptId, QuestionId, AnsweredAtUtc
FROM   assessment.AttemptAnswers;


-- ROW_NUMBER() OVER (ORDER BY ...) forces a SORT on columns with no index.
-- TOP (1) ... ORDER BY rn DESC returns just the last row number (= total rows),
-- so the screen only receives 1 row, but the big sort still runs on all 2M.
SELECT TOP (1)
       ROW_NUMBER() OVER (ORDER BY AnsweredAtUtc, Id) AS rn
FROM   @Answers
ORDER BY rn DESC
-- Turns OFF the feature that lets the optimizer see the real table-variable
-- row count. With it off, the optimizer estimates 1 row.
OPTION (USE HINT ('DISABLE_DEFERRED_COMPILATION_TV'));
GO
-- Look at the plan: the Sort operator has a yellow warning triangle.
-- Estimated rows = 1, Actual rows = 2,000,000.


/*---------------------------------------------------------------------
THE fix (give the optimizer accurate information)
---------------------------------------------------------------------*/

-- A #temp table gets statistics, and the plan is recompiled after the load,
-- so the optimizer sees the real row count.
CREATE TABLE #Answers
(
    Id                  bigint    NOT NULL,
    AssessmentAttemptId bigint    NOT NULL,
    QuestionId          bigint    NOT NULL,
    AnsweredAtUtc       datetime2 NOT NULL
);

INSERT INTO #Answers (Id, AssessmentAttemptId, QuestionId, AnsweredAtUtc)
SELECT TOP (2000000)
       Id, AssessmentAttemptId, QuestionId, AnsweredAtUtc
FROM   assessment.AttemptAnswers;

-- EXACT same query as Part A, only the table changed.
SELECT TOP (1)
       ROW_NUMBER() OVER (ORDER BY AnsweredAtUtc, Id) AS rn
FROM   #Answers
ORDER BY rn DESC;
-- Look at the plan: no warning, estimated rows is about 2,000,000,
-- and the Sort gets enough memory grant to finish in RAM.

DROP TABLE #Answers;
GO