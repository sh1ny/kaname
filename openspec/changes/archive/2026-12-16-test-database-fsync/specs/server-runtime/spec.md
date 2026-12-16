## MODIFIED Requirements

### Requirement: Each run mode uses its defined Postgres
The development and test run modes SHALL use an embedded Postgres whose data directory is never committed. Development and direct test invocations SHALL keep their data directories inside the server package. The default server test command and browser check SHALL use the system temporary directory for their disposable clusters. Staging and production run modes, and the self-host stack, SHALL connect to an external Postgres of version 16 or later.

#### Scenario: Test run needs no external database
- **WHEN** the server tests run on a Linux machine with a reachable Redis and no Postgres installed
- **THEN** the tests start an embedded Postgres and pass

#### Scenario: Embedded data is not tracked
- **WHEN** the embedded Postgres has created its data directory and `git status` runs
- **THEN** no file under that data directory is listed as untracked or modified

## ADDED Requirements

### Requirement: The test command uses a disposable Postgres cluster

The default server test command and browser check SHALL create a fresh embedded Postgres cluster for each invocation. They SHALL verify that `fsync` and `full_page_writes` are both off before handing the cluster to the tests. They SHALL NOT change those settings on an existing, development, or external database. The opt-in live SDE import SHALL keep the default durability settings because it measures import time and WAL growth.

#### Scenario: Tests in one invocation share a disposable cluster
- **WHEN** two test files run concurrently under the server test command
- **THEN** they reach the same postmaster, use separate databases, and report `fsync` and `full_page_writes` both off

#### Scenario: The next invocation ignores an interrupted run's data
- **WHEN** a prior test run left a damaged cluster on disk
- **THEN** the next test command uses a different, empty cluster and does not modify the old data directory

#### Scenario: A different database is configured
- **WHEN** the server test command is pointed at a development or external database rather than the configured embedded test database
- **THEN** it refuses before changing any database setting
