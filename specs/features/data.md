# Stored data

One encrypted database and one kind of backup, both starting at 1.0.5. Nothing
from the test builds before it is read.

- [x] DATA-1 A new database holds only the tables and columns the app uses
- [x] DATA-2 A database from a test build does not open, and is left untouched
- [x] DATA-3 A backup from a test build is refused and changes nothing
