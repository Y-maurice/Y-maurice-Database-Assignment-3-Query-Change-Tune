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




