## TASK 5
- 5.22 : A colleague wrote a query that takes the first 10 rows of the payments table to show the latest 10 payments on the
dashboard. Is it correct? Write the correct one

The colleague's query uses `TOP 10` without an `ORDER BY`, so SQL Server returns whichever 10 rows it reads first. The order is not guaranteed, "Latest" has to be defined explicitly with a sort.

