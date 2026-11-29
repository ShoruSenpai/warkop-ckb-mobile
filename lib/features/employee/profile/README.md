# Employee Profile

Profile reads `GET /employee/profile` through `employeeReadRepositoryProvider`. The view mapper follows Laravel's nested `employee` and `account` payloads and keeps employment details separate from account username, email, and role.

Cached profile data is labelled with its last successful GET time. Missing fields render as unavailable; HTTP authorization/server failures remain errors and do not use stale cache. The page is read-only and remains protected by the existing Employee route guard.
