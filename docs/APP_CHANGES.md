# VOICE Sadhana Tracker (Flutter) — App Change Log

| ID | Date | Area | Type | Contract impact | Flutter impact | Status |
|---|---|---|---|---|---|---|
| APP-001 | 2026-12-28 | Seva | fix | NONE | REQUIRED | Unreleased |

### APP-001 - Fix Seva peer replacement DTO mismatches   (2026-12-28)
- What changed: Updated `DioSevaRepository` and `SevaReplacementRequestDataDto` so replacement candidates accept `userId` (in addition to `id`), replacement requests send one `{ targetUserId }` per POST and accept either a single object or list response, and replacement response parsing accepts both contract names (`assignmentDate`, `sender*`, `recipient*`) and live backend names (`sevaDate`, `requester*`, `targetUser*`). Replaced bare `catch (_)` blocks with `AppFailure.fromUnexpected(..., context: ...)`.
- Why: "Request Replacement" on the Seva tab crashed with a `TypeError` and showed "Something went wrong, please try again" against the live Render backend.
- Endpoints / schemas / error codes: `GET /seva/assignments/{id}/replacement-candidates`, `POST /seva/assignments/{id}/replacement-requests`, `SevaReplacementResponse`.
- Screens affected: Seva tab (assignment detail replacement flow).
- Tests added or changed: Verified existing `test/seva_test.dart` (`6/6` passed).
- Files changed: `lib/features/seva/data/dio_seva_repository.dart`, `lib/features/seva/data/seva_dtos.dart`, `docs/APP_CHANGES.md`.
