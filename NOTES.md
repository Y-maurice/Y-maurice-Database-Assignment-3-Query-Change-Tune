## TASK 5
- 5.22 : A colleague wrote a query that takes the first 10 rows of the payments table to show the latest 10 payments on the
dashboard. Is it correct? Write the correct one

The colleague's query uses `TOP 10` without an `ORDER BY`, so SQL Server returns whichever 10 rows it reads first. The order is not guaranteed, "Latest" has to be defined explicitly with a sort.

## Task 6 - Reading the Plan

The query returns the 15 invoices with the biggest remaining amount (still unpaid and past due), together with the student number.




![statistics](screenshots/task06/06_statistics_io_time.png)
![plan](screenshots/task06/06_actual_plan.png)


| Step | Operator | What it did | Why SQL Server chose it |
|---|---|---|---|
| 1 | Clustered Index Scan on `Invoices` (76% of the cost) | Read the whole table (700,001 rows) and kept the 401,643 rows that match the WHERE | The WHERE compares two columns with each other (`PaidAmount < TotalAmount`) and `DueAtUtc` has no index, so a seek was not possible |
| 2 | Compute Scalar (right) | Calculated `Remaining = TotalAmount - PaidAmount` for every row | `Remaining` is needed for the sort |
| 3 | Index Scan (nonclustered) on `StudentProfiles` | Read `Id` and `StudentNumber` from the narrow unique index | Only two columns are needed, so this is cheaper than reading the whole table |
| 4 | Clustered Index Seek on `StudentProfiles` | Executed 0 times | This is the nested-loops branch of the adaptive join. It was not used |
| 5 | Adaptive Join (ran as Hash Match) | Joined invoices to students on `StudentId = Id` | Too many rows for nested loops (see properties below) |
| 6 | Sort (Top N Sort) | Kept only the 15 rows with the largest `Remaining` | `TOP 15` does not need a full sort |
| 7 | Parallelism (Gather Streams) | Merged the results of the parallel threads | The plan ran in parallel |
| 8 | Top | Returned the first 15 rows | `TOP (15)` |
| 9 | Compute Scalar (left) | Calculated the `Urgency` CASE for only those 15 rows | It is not needed earlier, so SQL Server postponed it until only 15 rows were left |

### Statistics (Messages tab)
| Number | Value | Meaning |
|---|---|---|
| Scan count (both tables) | 9 | The tables were scanned by 8 parallel threads (+1 for the coordinator) |
| Logical reads `Invoices` | 11,007 | 8 KB pages read from memory (about 86 MB, the whole table) |
| Logical reads `StudentProfiles` | 2,343 | about 18 MB |
| Physical reads | 2 each | Pages read from disk on demand |
| Read-ahead reads | 10,449 / 2,208 | Pages SQL Server prefetched from disk in big chunks. They are high because the cache was cold |
| Worktable | all 0 | No temporary work space was used, so there was no spill |
| CPU time | 590 ms | The CPU time of all threads added together |
| Elapsed time | 278 ms | The real waiting time. It is smaller than CPU time because threads ran in parallel |


### Operator properties

**Clustered Index Scan (`Invoices`)** ![props](screenshots/task06/06_props_index_scan.png)
- Actual Number of Rows Read = 700,001: the whole table was read. Actual Number of Rows = 401,643: rows left after the filter.
- Number of Executions = 8: it ran on 8 parallel threads.
- Actual Execution Mode = Batch: rows are processed in groups (450 batches of about 900 rows) instead of one by one, which is faster for big scans.
- Estimated Operator Cost = 7.91 (76%): this is the most expensive step. Estimated I/O cost (7.72) is much bigger than CPU cost (0.19), so most of the cost is reading pages.
- Forced Index / ForceScan / ForceSeek = False: no hints, the optimizer chose by itself.
- Estimated Rows = 205,304 

**Adaptive Join** ![props](screenshots/task06/06_props_adaptive_join.png)
- Is Adaptive = True: it can choose between hash join and nested loops while running.
- Adaptive Threshold Rows = 6,951: below this many rows it would use nested loops, above it a hash join. It got 401,643 rows, so it used a hash join (Actual Join Type = HashMatch).
- Hash Keys Build = `Invoices.StudentId`, Probe = `StudentProfiles.Id`: it builds a hash table from the invoices and looks up each student in it.
- BitmapCreator = True: the join builds a bitmap that lets the `StudentProfiles` scan skip students that have no matching invoice. This is why that scan returned only 306,325 of 419,597 rows.
- Estimated Operator Cost = 0%: the join itself is cheap. The cost is in the scans below it.
- Rebinds = 0, Rewinds = 0: these only matter for nested loops.



## Task 7 - Make It Faster

I first ran the script from the task that creates the production indexes, so the plans look like the real ones. For each query I compared the plan and the logical reads before and after (`SET STATISTICS IO ON`).

**The common cause:** SQL Server can only seek in an index when the column is compared as it is, because the index is sorted by the column's values. When the column is wrapped in a function, arithmetic or an implicit conversion, SQL Server has to calculate a value for every row, so it scans the whole index. Every fix below keeps the column alone on one side of the comparison. The result stays identical.

### 7.1 - Users registered in March 2026
![before](screenshots/task07/7.1_before.png) ![after](screenshots/task07/7.1_after.png)

**Problem:** `YEAR(CreatedAtUtc) = 2026 AND MONTH(CreatedAtUtc) = 3` puts functions around the column. SQL Server cannot seek in `IX_Users_CreatedAtUtc`, so the plan shows an Index Scan of the whole index. The row estimate (19,536) was also far from the actual (6,928), because statistics cannot be used through a function

**Fix:** compare the bare column to a range: `CreatedAtUtc >= '2026-03-01' AND CreatedAtUtc < '2026-04-01'`. The end date is exclusive so that all of 31 March is included. The plan changes to an Index Seek and logical reads drop.

### 7.2 - Payments of the last 30 days
![before](screenshots/task07/7.2_before.png) ![after](screenshots/task07/7.2_after.png)

**Problem:** `DATEDIFF(DAY, PaidAtUtc, SYSUTCDATETIME()) <= 30` applies a function to the column, so `IX_Payments_PaidAtUtc` is scanned in full to return 13,916 rows.

**Fix:** `PaidAtUtc >= DATEADD(DAY, -30, CAST(SYSUTCDATETIME() AS date))`. The calculation moves to the right side and is evaluated once. `CAST ... AS date` keeps the same meaning as `DATEDIFF(DAY, ...)`, which counts calendar days, so the same rows are returned. 

### 7.3 - Last names starting with "Abd"
![before](screenshots/task07/7.3_before.png) ![after](screenshots/task07/7.3_after.png)

**Problem:** `LEFT(LastName, 3) = N'Abd'` makes SQL Server cut the first 3 characters of every last name before comparing, so `IX_Users_LastName` is scanned in full.

**Fix:** `LastName LIKE N'Abd%'`. The column is untouched and the pattern starts with fixed characters, so SQL Server seeks to the first name starting with "Abd" and reads only that range. Logical reads: FILL. This only works when the fixed part is at the front. A pattern starting with `%` cannot seek.

### 7.4 - Row with Id + 1 = 58001
![before](screenshots/task07/7.4_before.png) ![after](screenshots/task07/7.4_after.png)

**Problem:** `Id + 1 = 58001` does arithmetic on the column, so SQL Server cannot use the primary key. The plan shows a Clustered Index Scan over about 12 million rows of `AuditLogs` .

**Fix:** do the math myself: `Id = 58000`. Now the column is compared as it is and SQL Server does a Clustered Index Seek that reads one row . Same row.

### 7.5 - Invoice by number (data types)
![before](screenshots/task07/7.5_before.png) ![after](screenshots/task07/7.5_after.png)

**Problem:** `InvoiceNumber` is `varchar`, but the value was written as `N'...'` (`nvarchar`). `nvarchar` has higher data type precedence, so SQL Server converts the column for every row (`CONVERT_IMPLICIT`). The plan shows a warning on the SELECT operator and cannot do a clean seek on `IX_Invoices_Number`.

**Fix:** write the value as `varchar` (`'LAB-INV-2026-000001'`, no `N`). The types match, so there is no conversion and no warning, and the plan uses an Index Seek . Same row.

### 7.6 - Login screen
![before](screenshots/task07/7.6_before.png) ![after](screenshots/task07/7.6_after.png)

**Problem:** `UPPER(Email) = UPPER(@Email)` puts a function on the column, so `IX_Users_Email` is scanned in full. It is also unnecessary: the collation of `Email` is `FILL` (case-insensitive), so `=` already ignores case.

**Fix:** `WHERE Email = @Email`. Same row, Index Seek, logical reads: FILL. This is only valid because the collation is case-insensitive. With a case-sensitive collation, removing `UPPER` would change the results.

### 7.7 - Search screen with an optional value
![before](screenshots/task07/7.7_before.png) ![after](screenshots/task07/7.7_after.png)

**Problem:** `WHERE (@LastName IS NULL OR LastName = @LastName)` must work for any value, including NULL (meaning "show everyone"). One cached plan has to cover both cases, so SQL Server builds a generic plan that scans the index and tests the OR for every row

**Fix:** add `OPTION (RECOMPILE)`. The plan is built for the actual value, the NULL branch disappears, and the query seeks on `IX_Users_LastName`. With a NULL value it still returns everyone. **Trade-off:** the query is compiled on every execution, which is acceptable for a search screen. Another option is two separate statements with `IF @LastName IS NULL ... ELSE ...`.

### 7.8 - One more case: ISNULL around a column

**Problem:** `ISNULL(PaidAtUtc, '19000101') >= '2026-10-01'` wraps the column in a function, so the index on `PaidAtUtc` can only be scanned 

**Fix:** `PaidAtUtc >= '2026-10-01'`. Payments with a NULL date are excluded just as before, because the replacement date was outside the range, so the result is identical.

Other common ways to cause the same problem: a leading wildcard (`LIKE '%x'`)


## Task 8: When the Estimate Is Wrong

In this demo I loaded 2,000,000 rows from `assessment.AttemptAnswers` into a table variable and ran a `ROW_NUMBER() OVER (ORDER BY AnsweredAtUtc, Id)` query, which forces a Sort on columns with no index. A table variable has no statistics, so SQL Server estimated **1 row** while **2,000,000 rows** actually arrived. A sort's memory grant is decided before the query starts, based on the estimated row count, and it cannot grow while the query runs. The optimizer therefore granted the minimum memory, the sort ran out of it, and the Sort operator showed a warning that it used tempdb to spill data during execution. The **spill level** shows how bad the spill was. Level 1 means the sort wrote sorted chunks to tempdb and merged them in a single pass. Level 2 or higher means even those chunks were too large, so SQL Server had to split and re-read the data repeatedly, which is much slower. A spill is slow because memory works in nanoseconds while tempdb is on disk, so every spilled page costs a disk write and a disk read, and it competes with other queries using tempdb. To fix it, I replaced the table variable with a `#temp` table. A temp table has statistics and the plan is recompiled after the load, so the optimizer estimated about 2,000,000 rows, granted enough memory, and the sort finished in RAM with no warning. Other fixes are `OPTION (RECOMPILE)`, an index that already provides the sort order so no Sort is needed, or selecting fewer and narrower columns so each sorted row is smaller.


## Task 10 - Numbers or GUIDs for ids?

 use numbers (`int` / `bigint IDENTITY` or a SEQUENCE) as the default. Use GUIDs when ids must be created outside the database or must be globally unique (between many servers), and then use sequential ones.

| | Number (int/bigint) | GUID (`NEWID()`) | Sequential GUID (`NEWSEQUENTIALID()`) |
|---|---|---|---|
| Size | 4 / 8 bytes | 16 bytes | 16 bytes |
| Insert pattern | always at the end of the index | random place in the index | mostly at the end |
| Page splits / fragmentation | none | many | few |
| Readable and easy to debug | yes | no | no |
| Merging data from several systems | collisions | safe | safe |
| Guessable (`/student/1001`, `/1002`) | yes | no | partly predictable |

**Numbers:** small, fast, sequential, so new rows are appended to the clustered index and indexes stay small. Downsides: the database must hand them out, they are guessable and reveal how many rows exist, they collide when merging databases, `int` runs out at about 2.1 billion, and gaps appear (see Task 3).

**GUIDs:** can be generated anywhere without a round trip, are unique across systems and cannot be guessed. Downsides: they are 16 bytes and random, so each insert lands in a random page of the clustered index. This causes page splits, fragmentation, poor cache use and larger indexes, and writes become slower as the table grows.

**Sequential GUID:** keeps global uniqueness but increases over time, so inserts behave almost like numbers. `NEWSEQUENTIALID()` works only as a column default, and the sequence can restart from a lower range after a server restart. GUIDs generated in the application must follow SQL Server's byte order to be truly sequential.
