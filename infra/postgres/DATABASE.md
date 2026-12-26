# Fairyland PostgreSQL files

Database: **PostgreSQL** (`fairylandb`)  
Docker port on this PC: **15432**  
User / password: `fairyland` / `fairyland`

All files below are PostgreSQL compatible.

## Which file to use

| File | Use |
| --- | --- |
| `fairyland_import.sql` | Import or run schema. Plain SQL, no `\connect`. Connect to `fairylandb` first. |
| `fairyland_demo_import.sql` | Optional demo users, school data, and local test rows. Run after the schema file. |
| `fairyland_full_import.sql` | Schema + demo/test data in one import file. |
| `queries.sql` | Ready-to-run checks for users, OTP, courses, enrollments, and payments. |
| `schema.sql` | Docker first-boot schema (`\connect fairylandb`). |
| `fairyland_complete_schema.sql` | psql script that creates the database and all tables. |
| `00_bootstrap.sql` | Create `fairylandb` if it does not exist. |
| `seed_test_users.sql` | Local admin and student login accounts. |
| `seed_catalog.sql` | Coaching catalog subjects, History courses, lessons, enrollment. |
| `seed_school_student.sql` | School student class, fees, attendance, notices, leave, events. |
| `seed_coaching_assessments.sql` | Coaching math course, quiz, and practice test. |
| `seed_defaults.sql` | Menu rights and HRM leave policies. |
| `seed_test_data.sql` | Combined seed file loaded on fresh Docker volumes. |

## Import the schema file

pgAdmin / DBeaver:

1. Create database `fairylandb` if needed.
2. Connect to `fairylandb`.
3. Open or import `infra/postgres/fairyland_import.sql` and execute.

psql:

```powershell
psql -h localhost -p 15432 -U fairyland -d postgres -v ON_ERROR_STOP=1 -f infra/postgres/00_bootstrap.sql
psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_import.sql
```

Windows, no local psql:

```powershell
.\infra\postgres\import_postgres.ps1
.\infra\postgres\import_postgres.ps1 -WithDemo
.\infra\postgres\process_test_data.ps1
```

## Run queries

Open `infra/postgres/queries.sql` in pgAdmin or DBeaver while connected to `fairylandb`, then run the statement you need.

```powershell
Get-Content infra\postgres\queries.sql | docker exec -i fairyland-postgres-1 psql -U fairyland -d fairylandb
```

## Rebuild import files after schema changes

```powershell
.\infra\postgres\build_complete_schema.ps1
.\infra\postgres\build_import_files.ps1
```
