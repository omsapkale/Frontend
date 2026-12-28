# VOICE Sadhana Tracker (Flutter) — App Change Log

| ID | Date | Area | Type | Contract impact | Flutter impact | Status |
|---|---|---|---|---|---|---|
| APP-002 | 2026-12-28 | Seva | feat | NONE | REQUIRED | Unreleased |
| APP-001 | 2026-12-28 | Seva | fix | NONE | REQUIRED | Unreleased |

### APP-002 - Swipeable weekly Seva roster & booked devotee names   (2026-12-28)
- What changed: Replaced the full month calendar in the Seva Roster tab with a compact Mon–Sun week strip (with Prev/Next week arrows) and a horizontally swipeable day detail pane. Updated `WeeklySevaRosterDataDto.fromJson` to also parse the live backend's flat `assignments` list when `cells` is empty, and updated `SevaDayDetailPane` to merge `assignedDevoteeNames` with matching roster assignment names and display `Booked · <name>` instead of only `Full`.
- Why: Devotees found the full month calendar overly complex when viewing/booking the current week, and booked Seva slots showed `Full` without revealing who booked them.
- Endpoints / schemas / error codes: `GET /seva/roster/weekly`, `GET /seva/availability`.
- Screens affected: Seva Roster tab (`SevaHomeScreen`) and day detail (`SevaDayDetailPane`).
- Tests added or changed: Verified `test/seva_test.dart` (`6/6` passed).
- Files changed: `lib/features/seva/presentation/seva_home_screen.dart`, `lib/features/seva/presentation/seva_day_detail_screen.dart`, `lib/features/seva/data/seva_dtos.dart`, `docs/APP_CHANGES.md`.

### APP-001 - Fix Seva peer replacement DTO mismatches   (2026-12-28)
- What changed: Updated `DioSevaRepository` and `SevaReplacementRequestDataDto` so replacement candidates accept `userId` (in addition to `id`), replacement requests send one `{ targetUserId }` per POST and accept either a single object or list response, and replacement response parsing accepts both contract names (`assignmentDate`, `sender*`, `recipient*`) and live backend names (`sevaDate`, `requester*`, `targetUser*`). Replaced bare `catch (_)` blocks with `AppFailure.fromUnexpected(..., context: ...)`.
- Why: "Request Replacement" on the Seva tab crashed with a `TypeError` and showed "Something went wrong, please try again" against the live Render backend.
- Endpoints / schemas / error codes: `GET /seva/assignments/{id}/replacement-candidates`, `POST /seva/assignments/{id}/replacement-requests`, `SevaReplacementResponse`.
- Screens affected: Seva tab (assignment detail replacement flow).
- Tests added or changed: Verified existing `test/seva_test.dart` (`6/6` passed).
- Files changed: `lib/features/seva/data/dio_seva_repository.dart`, `lib/features/seva/data/seva_dtos.dart`, `docs/APP_CHANGES.md`.
