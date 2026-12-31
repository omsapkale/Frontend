# VOICE Sadhana Tracker (Flutter) — App Change Log

| ID | Date | Area | Type | Contract impact | Flutter impact | Status |
|---|---|---|---|---|---|---|
| APP-041 | 2027-01-01 | Morning Program & Roles | feat | ADDITIVE | REQUIRED | Unreleased |
| APP-040 | 2026-12-31 | Notifications | feat | NONE | REQUIRED | Unreleased |
| APP-039 | 2026-12-31 | Notifications | feat | NONE | REQUIRED | Unreleased |
| APP-038 | 2026-12-31 | Analytics | feat | NONE | REQUIRED | Unreleased |
| APP-037 | 2026-12-31 | Profile & Notifications | feat | NONE | REQUIRED | Unreleased |
| APP-036 | 2026-12-31 | Profile | feat | NONE | REQUIRED | Unreleased |
| APP-035 | 2026-12-31 | Preacher | feat | NONE | REQUIRED | Unreleased |
| APP-034 | 2026-12-31 | Preacher | feat | NONE | REQUIRED | Unreleased |
| APP-033 | 2026-12-31 | Preacher & Profile | feat | NONE | REQUIRED | Unreleased |
| APP-032 | 2026-12-31 | Theme & Artwork | feat | NONE | REQUIRED | Unreleased |
| APP-031 | 2026-12-31 | Theme & Artwork | feat | NONE | REQUIRED | Unreleased |
| APP-030 | 2026-12-31 | IM & Seva | feat | NONE | REQUIRED | Unreleased |
| APP-029 | 2026-12-31 | IM & Seva | fix | NONE | REQUIRED | Unreleased |
| APP-028 | 2026-12-31 | Theme & Artwork | feat | NONE | REQUIRED | Unreleased |
| APP-027 | 2026-12-31 | IM & Seva | fix | NONE | REQUIRED | Unreleased |
| APP-026 | 2026-12-31 | Theme & UI | feat | NONE | REQUIRED | Unreleased |
| APP-025 | 2026-12-31 | IM & Navigation | feat | NONE | REQUIRED | Unreleased |
| APP-024 | 2026-12-31 | IM & Profile | feat | NONE | REQUIRED | Unreleased |
| APP-023 | 2026-12-31 | IM | feat | NONE | REQUIRED | Unreleased |
| APP-022 | 2026-12-30 | IM & Seva | feat | NONE | REQUIRED | Unreleased |
| APP-021 | 2026-12-30 | Preacher, Ranks & IM | feat | NONE | REQUIRED | Unreleased |
| APP-020 | 2026-12-30 | Sadhana | feat | NONE | REQUIRED | Unreleased |
| APP-019 | 2026-12-30 | Profile | feat | NONE | REQUIRED | Unreleased |
| APP-018 | 2026-12-30 | Sadhana | feat | NONE | REQUIRED | Unreleased |
| APP-017 | 2026-12-30 | Analytics | feat | NONE | REQUIRED | Unreleased |
| APP-016 | 2026-12-30 | Analytics | feat | NONE | REQUIRED | Unreleased |
| APP-015 | 2026-12-30 | Shell & Error Handling | fix | NONE | REQUIRED | Unreleased |
| APP-014 | 2026-12-30 | UI Polish | feat | NONE | REQUIRED | Unreleased |
| APP-013 | 2026-12-30 | Theme & Artwork | feat | NONE | REQUIRED | Unreleased |
| APP-012 | 2026-12-30 | Theme & UX | feat | NONE | REQUIRED | Unreleased |
| APP-011 | 2026-12-30 | Comeback | feat | ADDITIVE | REQUIRED | Unreleased |
| APP-004 | 2026-12-28 | Seva | feat | NONE | REQUIRED | Unreleased |
| APP-003 | 2026-12-28 | Seva | fix | NONE | REQUIRED | Unreleased |
| APP-002 | 2026-12-28 | Seva | feat | NONE | REQUIRED | Unreleased |
| APP-001 | 2026-12-28 | Seva | fix | NONE | REQUIRED | Unreleased |

### APP-041 - Add Morning Program Incharge module & single-designation rule   (2027-01-01)
- What changed: Added the complete `morning_program` feature module (domain models, devotional notification engine with categories A–G, rotation, duplicate suppression, and 7/15/30-day milestones, mock + Dio repositories, MP Incharge Attendance/Insights/Handover screen, read-only My Morning Program self-view, and read-only Preacher MP tab with silent mismatch flags). Enforced single centre designation in `DevoteeCentreRolesNotifier` and converted the Preacher Role Appointment sheet to single-select radio buttons.
- Why: Support Morning Program attendance recording by MP Incharge (with Main/Backup & temporary handover/reclaim, configurable centre activities, optional reasons, ON_BREAK snapshot lock, and Tuesday 00:00:00 IST lock) while preventing multiple concurrent designations.
- Endpoints used: `/mp-incharge/appointments/{current,history}`, `/mp-incharge/handovers`, `/mp-incharge/handovers/{id}/{decision,reclaim}`, `/centres/{centreId}/morning-program/activities`, `/mp-incharge/attendance`, `/mp-incharge/attendance/bulk`, `/mp-incharge/insights`, `/morning-program/me`, `/preacher/devotees/{devoteeId}/morning-program`.
- Screens affected: `MpInchargeScreen`, `MyMorningProgramScreen`, `PreacherDevoteeProfileScreen` (MP tab + single-role sheet), `ProfileScreen` (My Morning Program + Role entry).
- Tests added or changed: Added `test/features/morning_program/morning_program_test.dart` (10 passing tests).
- Files changed: `lib/features/morning_program/**`, `lib/features/preacher/domain/devotee_centre_role.dart`, `lib/features/preacher/presentation/preacher_devotee_profile_screen.dart`, `lib/features/profile/presentation/profile_screen.dart`, `lib/core/config/feature_flags.dart`, `lib/core/router/app_routes.dart`, `lib/core/router/app_router.dart`, `test/features/morning_program/morning_program_test.dart`, `docs/APP_CHANGES.md`.

### APP-040 - Mirror 48h/30d notification retention in mock repository   (2026-12-31)
- What changed: Added `_pruneExpired()` to `MockNotificationRepository` (called on `fetchNotifications` and `fetchUnreadCount`) so ephemeral daily alerts (`SADHANA_DEADLINE`, `OFFERING_ALERT`, `SEVA_REMINDER`) expire automatically after 48 hours while decision/completion updates (`SEVA_COMPLETION`, etc.) remain visible for 30 days.
- Why: Match the backend retention policy during mock testing and keep the unread count accurate.
- Endpoints used: None.
- Screens affected: `NotificationsScreen` (mock mode).
- Tests added or changed: Added `prunes daily alerts older than 48h while keeping decisions up to 30d` in `test/notifications_test.dart`.
- Files changed: `lib/features/notifications/data/mock_notification_repository.dart`, `test/notifications_test.dart`, `docs/APP_CHANGES.md`.

### APP-039 - Redesign Notifications into clean Unread/Read/All inbox   (2026-12-31)
- What changed: Added `AppSlidingPillTabs` (`Unread (N) | Read | All`, defaulting to `Unread`) to `NotificationsScreen`. Replaced thick blue-bordered boxes and 3 stacked badges per notification with one hairline-separated inbox card featuring a tiny warm-gold unread dot, soft tinted icon circle, bold title, compact relative timestamp (`2h`, `3h`, `7h`), and 2-line preview. Tapping any row marks it read and opens a clean detail bottom sheet. Also compacted `Spiritual Encouragement` below to match the same hairline-row style.
- Why: Make the Notifications centre clean, calm, and professional while keeping read notifications tucked away from the active unread inbox.
- Endpoints used: Existing `/notifications` endpoints (`list`, `unread-count`, `read`, `read-all`).
- Screens affected: `NotificationsScreen`.
- Tests added or changed: Updated `test/notifications_test.dart` to test `Unread (3)` → open row → `Read` tab → `Mark all`.
- Files changed: `lib/features/notifications/presentation/notifications_screen.dart`, `test/notifications_test.dart`, `docs/APP_CHANGES.md`.

### APP-038 - Compact Performance Overview into unified Option A card   (2026-12-31)
- What changed: Replaced the 8 separate glowing KPI boxes in `SadhanaAnalyticsScreen` (`_KpiGrid`) with a single unified `Performance Overview` card keeping all 8 metrics visible in ~60% less vertical height: 2 hero metrics (`Overall Sadhana` with trend pill + `Consistency`), a 4-column mini stats row (`Streak`, `Best`, `Weekly`, `Monthly`), and a compact `Best Category` footer strip. Added a `Details >` button on the header opening `_showKpiDetailsSheet` with every metric's full explanation note.
- Why: Remove visual crowding while preserving every metric and explanation.
- Endpoints used: None.
- Screens affected: `SadhanaAnalyticsScreen`.
- Tests added or changed: Verified `test/sadhana_analytics_test.dart` and `test/sadhana_test.dart`.
- Files changed: `lib/features/sadhana/presentation/sadhana_analytics_screen.dart`, `docs/APP_CHANGES.md`.

### APP-037 - Move Daily 9 PM reminder to Notifications and inline Residence Status   (2026-12-31)
- What changed: Moved the `Daily 9 PM IST Sadhana Reminder` toggle out of `Profile → Preferences` and into the `Notifications` settings screen (`SpiritualNotificationSettingsScreen`), titled cleanly as `Notifications`. Moved `Residence Status` directly into the main Profile info card alongside Mobile, Email, Centre, Sadhana Group, Counsellor, and Joined, and removed the standalone `Residence Status (Read-Only)` card.
- Why: Keep `Profile → Overview` cleaner and group all notification settings in one place.
- Endpoints used: Existing `PATCH /users/me/notification-settings`.
- Screens affected: `ProfileScreen`, `SpiritualNotificationSettingsScreen`.
- Tests added or changed: Updated `test/profile_test.dart` and `test/users_counsellor_test.dart`.
- Files changed: `lib/features/notifications/presentation/spiritual_notification_settings_screen.dart`, `lib/features/profile/presentation/profile_screen.dart`, `test/profile_test.dart`, `test/users_counsellor_test.dart`, `docs/APP_CHANGES.md`.

### APP-036 - Clean up Profile Requests tab across all user roles   (2026-12-31)
- What changed: Redesigned `_RequestsSection` in `ProfileScreen` into a calm, grouped layout matching `Profile → Overview` and `Preacher`: a compact `Pause Seva (On Break)` toggle card (hidden for IM), a single `New Request` card with 3 tappable rows (`Residence Status`, `Counsellor Change`, `Centre Transfer`), and a unified `Active Requests · N` list with subtle status dots and tap-to-review sheets (including Withdraw for pending requests). Removed 3 giant empty-state blocks, verbose technical paragraphs, and `[Proposed]` labels. Replaced inline `TextEditingController.dispose()` in the new Residence Status sheet with a safe `StatefulWidget`.
- Why: Make `Profile → Requests` uncluttered, consistent, and easy to understand for every user role.
- Endpoints used: None (reuses existing On Break, Residence Status, Counsellor Change, and Centre Transfer endpoints).
- Screens affected: `ProfileScreen` (`Requests` tab).
- Tests added or changed: Updated `test/profile_test.dart` to verify `New Request` grouped rows cleanly at `320 dp @ 2.0x`.
- Files changed: `lib/features/profile/presentation/profile_screen.dart`, `test/profile_test.dart`, `docs/APP_CHANGES.md`.

### APP-035 - Clean up Preacher Approvals and Requests into inbox rows   (2026-12-31)
- What changed: Redesigned `_RegistrationsSection`, `_RequestsSection`, and `CentreTransferPendingSection` into compact hairline-separated inbox rows matching the `Devotees` tab. Removed verbose technical explanations (`FeatureFlags.preacherOnboarding`, `[Proposed]` badges, raw `c-ggd -> c-nyc` IDs) and repeated chunky Approve/Reject buttons. Tapping any row now opens a clean Review bottom sheet showing full details plus Approve and Reject actions (still requiring a mandatory reason on Reject).
- Why: Keep all three Preacher tabs calm, consistent, and effortless to scan.
- Endpoints used: None (reuses existing Preacher & Centre Transfer approval endpoints).
- Screens affected: `PreacherDashboardScreen` (`Approvals` & `Requests`), `CentreTransferPendingSection`.
- Tests added or changed: Updated `test/preacher_test.dart` to test tapping a registration row → Review sheet → Reject mandatory reason, and verify clean headers.
- Files changed: `lib/features/preacher/presentation/preacher_dashboard_screen.dart`, `lib/features/centre_transfer/presentation/centre_transfer_pending_section.dart`, `test/preacher_test.dart`, `docs/APP_CHANGES.md`.

### APP-034 - Clean up Preacher Dashboard into compact, scannable layout   (2026-12-31)
- What changed: Replaced the 4 large KPI tiles with 2 compact overview tiles (`Devotees` and `Pending`). Collapsed 3 stacked pill bars into 1 clean `AppSlidingPillTabs` (`Devotees | Approvals (N) | Requests (N)`) plus a single search row with a Filter icon button opening `_MonitoringFilterSheet` (Relationship & Sadhana Group filters with active gold dot). Replaced the 3-line technical deduplication note with a single `N devotees · Read-only` line. Replaced capsule-filled devotee cards with a single hairline-separated grouped card displaying initials avatar, full name, and clean subtitle `<Group> · Counselee` or `<Group> · Resident` (omitting Member ID and `"Both"` as requested).
- Why: Make the Preacher Dashboard calm, uncluttered, and effortless to scan at a glance.
- Endpoints used: None (reuses existing Preacher & Groups providers).
- Screens affected: `PreacherDashboardScreen`.
- Tests added or changed: Updated `test/preacher_test.dart` to verify the clean row labels, hidden Member ID/`Both`, and `Approvals (2)` / `Requests (2)` tabs.
- Files changed: `lib/features/preacher/presentation/preacher_dashboard_screen.dart`, `test/preacher_test.dart`, `docs/APP_CHANGES.md`.

### APP-033 - Redesign Preacher devotee profile and add Role Appointment   (2026-12-31)
- What changed: Redesigned `PreacherDevoteeProfileScreen` Profile tab into a clean, professional grouped layout (matching `ProfileScreen`): circular avatar + identity header, structured `Devotee Details` card (`Member ID`, `Mobile`, `Email`, `Centre`, `Sadhana Group`, `Relationship`, `Residence`, `Account Status`, `Appointed Role`, `Counsellor`, `Joined`), and grouped `Preacher Controls` rows (no noisy capsule wall or chunky stacked buttons). Added `DevoteeCentreRole` (`IM`, `OC (Overall Coordinator)`, `Morning Program Incharge`, `Kitchen Incharge`) and shared `devoteeCentreRolesProvider`. Added **`Role Appointment`** under `Preacher Controls` opening a multi-select sheet for those 4 roles. Updated `ProfileScreen → Account → Role` to reflect any appointed role(s) (opening `ImRoleScreen` for IM, or an `Appointed Roles` sheet noting upcoming dashboards for future roles). Added optional nullable fields (`profilePhotoUrl`, `mobileNumber`, `email`, `counsellorName`, `joinedAt`) to `MonitoredDevoteeItem` with fake dev mock values.
- Why: Make devotee profiles clean and professional for preachers and prepare the shared role appointment UI for OC, Morning Program Incharge, and Kitchen Incharge ahead of backend contract support.
- Endpoints used: Existing preacher actions (`promote`, `residence`, `suspend`/`reactivate`). Note: role appointment for OC / Morning Program Incharge / Kitchen Incharge is client-side state until backend endpoints are added.
- Screens affected: `PreacherDevoteeProfileScreen`, `ProfileScreen`.
- Tests added or changed: Verified `test/preacher_test.dart`, `test/profile_test.dart`, and `test/widget_test.dart`.
- Files changed: `lib/features/preacher/domain/devotee_centre_role.dart`, `lib/features/preacher/domain/preacher_models.dart`, `lib/features/preacher/data/mock_preacher_repository.dart`, `lib/features/preacher/presentation/preacher_devotee_profile_screen.dart`, `lib/features/profile/presentation/profile_screen.dart`, `docs/APP_CHANGES.md`.

### APP-032 - Add full-bleed devotional header to Preacher screen   (2026-12-31)
- What changed: Added `SpiritualArtworkSlot.preacherHeader` (`assets/images/spiritual_preacher_header.jpg` — Nārada Muni blessing young Dhruva Mahārāja) and added `AppRoutes.branchPreacher` to `hasFullBleedHero` in `AdaptiveAppShell` so the artwork flows edge-to-edge behind the status bar, `"Preacher"` title, `?`, bell, and avatar icons. Framed at `height: 275`, `Alignment(0.05, 0.05)`, and `topScrim: true` to match **Seva** and **Ranks** cleanly without cropping either character.
- Why: Give the Preacher monitoring section the same cohesive devotional hero design as the other main tabs.
- Endpoints used: None.
- Screens affected: `PreacherDashboardScreen`, `AdaptiveAppShell`.
- Tests added or changed: Verified `test/preacher_test.dart` and `test/widget_test.dart`.
- Files changed: `assets/images/spiritual_preacher_header.jpg`, `lib/core/theme/spiritual_artwork.dart`, `lib/core/router/adaptive_shell.dart`, `lib/features/preacher/presentation/preacher_dashboard_screen.dart`, `docs/APP_CHANGES.md`.

### APP-031 - Extend Ranks hero behind top bar and increase banner visibility   (2026-12-31)
- What changed: Added `AppRoutes.branchLeaderboards` to `hasFullBleedHero` in `AdaptiveAppShell` so the Ranks hero painting flows seamlessly behind the status bar and `"Ranks"` header just like Sadhana and Seva. Slightly increased hero banner heights (`Sadhana` `230→280`, `Ranks` `225→275`, `Seva` `220→275`, `Sadhana Filling` `200→245`, `Welcome Back` `190→230`) and moved the bottom fade start from `0.72` to `0.80` (`[0.0, 0.80, 0.92, 1.0]`).
- Why: Fix the solid top bar covering the Ranks banner and give all devotional hero images slightly more breathing room and visibility without turning them into full-screen images.
- Endpoints used: None.
- Screens affected: `AdaptiveAppShell`, `LeaderboardsScreen`, `SadhanaAnalyticsScreen`, `SevaHomeScreen`, `SadhanaQuickEntryScreen`, `WelcomeBackScreen`.
- Tests added or changed: Verified `test/leaderboards_test.dart`, `test/sadhana_test.dart`, `test/seva_test.dart`, and `test/widget_test.dart`.
- Files changed: `lib/core/router/adaptive_shell.dart`, `lib/core/theme/spiritual_artwork.dart`, `lib/features/sadhana/presentation/sadhana_analytics_screen.dart`, `lib/features/leaderboards/presentation/leaderboards_screen.dart`, `lib/features/seva/presentation/seva_home_screen.dart`, `lib/features/sadhana/presentation/sadhana_quick_entry_screen.dart`, `lib/features/comeback/presentation/welcome_back_screen.dart`, `docs/APP_CHANGES.md`.

### APP-030 - Add soft-remove action for custom Sevas   (2026-12-31)
- What changed: Added a destructive `Remove` button inside `_EditCustomSevaDialog` backed by `showAppConfirmationDialog` that calls the existing `PATCH /im/seva/custom/{id}` with `active: false`. Filtered inactive custom Sevas (`isCustom && !active`) out of `ImCatalogueSection` so removed custom Sevas immediately disappear from the IM list, Shortages, and Seva Roster while preserving past booking records.
- Why: Provide a clean removal workflow without adding a non-contract `DELETE` endpoint.
- Endpoints used: Existing `PATCH /im/seva/custom/{id}`.
- Screens affected: `ImCatalogueSection`, `_EditCustomSevaDialog`.
- Tests added or changed: Extended `test/im_test.dart` to test `Edit / Close` → `Remove` → confirm and assert the custom Seva disappears.
- Files changed: `lib/features/im/presentation/im_dashboard_screen.dart`, `test/im_test.dart`, `docs/APP_CHANGES.md`.

### APP-029 - Fix Create Custom Seva dialog failing to lay out   (2026-12-31)
- What changed: Replaced `AppSlidingPillTabs` (which uses `LayoutBuilder`, incompatible with `AlertDialog`'s `IntrinsicWidth`) inside `_CreateCustomSevaDialog` with an intrinsic-safe animated pill `Row` (`This Week | Tomorrow`). Added a widget test in `test/im_test.dart` that opens the dialog, enters a name, taps `Create`, and confirms the new custom Seva appears with zero exceptions.
- Why: Fix the dimmed/stuck screen when tapping `New Custom Seva`.
- Endpoints used: None.
- Screens affected: `ImCatalogueSection` (`_CreateCustomSevaDialog`).
- Tests added or changed: Extended `ImDashboardScreen` widget test in `test/im_test.dart` to exercise the full `New Custom Seva` dialog flow.
- Files changed: `lib/features/im/presentation/im_dashboard_screen.dart`, `test/im_test.dart`, `docs/APP_CHANGES.md`.

### APP-028 - Add uncropped Ranks and Sadhana Filling devotional headers   (2026-12-31)
- What changed: Added `SpiritualArtworkSlot.ranksHeader` (`assets/images/spiritual_ranks_header.jpg` — Krishna & Balarāma running with cowherd friends) and `SpiritualArtworkSlot.sadhanaEntryHeader` (`assets/images/spiritual_sadhana_entry_header.jpg` — Haridāsa Ṭhākura meditating in the cave). Added an optional subtle `topScrim` to `SpiritualHeroBackdrop` so bright-sky artwork keeps top white titles and icons legible. Applied `SpiritualHeroBackdrop` full-bleed on `LeaderboardsScreen` (`height: 225`, `Alignment(0, 0.65)`) and `SadhanaQuickEntryScreen` (`height: 200`, `Alignment(0.28, 0.0)`, transparent `extendBodyBehindAppBar: true` app bar) so all characters remain uncropped and blend cleanly into both Obsidian Black and Warm Parchment themes.
- Why: Match the devotional hero feel already present on Sadhana Analytics and Seva screens.
- Endpoints used: None.
- Screens affected: `LeaderboardsScreen`, `SadhanaQuickEntryScreen`.
- Tests added or changed: Verified `test/leaderboards_test.dart`, `test/sadhana_test.dart`, and `test/widget_test.dart`.
- Files changed: `assets/images/spiritual_ranks_header.jpg`, `assets/images/spiritual_sadhana_entry_header.jpg`, `lib/core/theme/spiritual_artwork.dart`, `lib/features/leaderboards/presentation/leaderboards_screen.dart`, `lib/features/sadhana/presentation/sadhana_quick_entry_screen.dart`, `docs/APP_CHANGES.md`.

### APP-027 - Fix custom Seva dialog crash, roster sync, and weekly shortages   (2026-12-31)
- What changed: Replaced immediate `TextEditingController.dispose()` calls after `showDialog` in `ImCatalogueSection` (`_createCustomSeva`, `_editCapacity`, `_editCustomSeva`) with dedicated `StatefulWidget` dialog classes that dispose controllers safely in `State.dispose()`. Added a `This Week | Tomorrow` scope selector inside Create Custom Seva and a `sharedCatalogue` store on `MockSevaRepository` so IM-created custom Sevas and capacity edits immediately appear in the Seva Roster, Catalogue, and availability (and trigger `sevaControllerProvider.notifier.refresh()`). Updated `MockImRepository.fetchShortages` and `ImController.loadAll` to query unfilled shortages across the remaining current week (today through Sunday) instead of only tomorrow, and displayed the active date range subtitle in `ImShortagesSection`.
- Why: Fix the `_dependents.isEmpty` assertion crash when creating a custom Seva, make newly added custom Sevas bookable in the Roster, and show the full week's unfilled shortages.
- Endpoints used: Existing `POST /im/seva/custom`, `PATCH /im/seva/custom/{id}`, `PATCH /im/seva/catalogue/{id}`, `GET /im/seva/shortages`.
- Screens affected: `ImCatalogueSection`, `ImShortagesSection`, `SevaHomeScreen` (Roster).
- Tests added or changed: Added tests in `test/im_test.dart` for multi-day weekly shortages and custom Seva visibility in the Seva Roster.
- Files changed: `lib/features/im/presentation/im_dashboard_screen.dart`, `lib/features/im/presentation/im_controller.dart`, `lib/features/im/data/mock_im_repository.dart`, `lib/features/seva/data/mock_seva_repository.dart`, `test/im_test.dart`, `docs/APP_CHANGES.md`.

### APP-026 - Apply Obsidian Black dark mode and Warm Parchment light mode   (2026-12-31)
- What changed: Replaced the peacock-blue dark palette with neutral Obsidian Black (`#09090B` background, `#141417`–`#25252B` charcoal surfaces, `#27272E` borders, keeping warm gold `#F2B84B`). Replaced the cold pale blue-gray light palette with Warm Parchment (`#F5EDE0` beige background, `#FFF9F0` ivory cream cards, `#EDE1CE` sand pills, `#DCCBB4` sandstone borders, `#8B5A2B` sandalwood brown primary buttons/active tabs, `#2C1D14` espresso text). Updated the center floating `+` FAB to a golden gradient in dark mode (with dark espresso icon) and a warm terracotta-gold gradient in light mode. Tightened the hero backdrop fade gradient so devotional photos stay clear and vivid across the top 72% before blending smoothly into the active background. Removed hardcoded blue/slate hex values in `AppSlidingPillTabs` and updated the `ErrorWidget` fallback color to `#09090B`.
- Why: Deliver the user-approved Obsidian Black dark theme and warm beige/sandalwood light theme, with a golden dark-mode `+` button and clearer Seva hero artwork under the fade.
- Endpoints used: None.
- Screens affected: All screens (global theme tokens), `AppFloatingNavBar`, `AppSlidingPillTabs`, `SpiritualHeroBackdrop`, `main.dart` error fallback.
- Tests added or changed: Verified with `flutter analyze` and `flutter test --dart-define=USE_MOCK=true`.
- Files changed: `lib/core/theme/app_colors.dart`, `lib/core/theme/spiritual_artwork.dart`, `lib/shared/widgets/app_floating_nav_bar.dart`, `lib/shared/widgets/app_sliding_pill_tabs.dart`, `lib/main.dart`, `docs/APP_CHANGES.md`.

### APP-025 - Unify IM management inside Seva tab and put Profile in IM bottom bar   (2026-12-31)
- What changed: Exported `ImCompletionsSection`, `ImShortagesSection`, and `ImCatalogueSection` from `ImDashboardScreen` and merged them into `SevaHomeScreen` for IM users behind a 4-option `AppSlidingPillTabs` (`Verify | Short | Sevas | Roster`). Replaced the `IM` bottom navigation tab with `Profile` (`Sadhana | Seva | (+) | Ranks | Profile`) so only Preachers keep the extra top-right Profile avatar.
- Why: Keep all IM Seva management in one place inside the `Seva` tab and give IM users the exact same clean symmetrical bottom navigation as every other devotee.
- Endpoints used: None (reuses existing IM & Seva providers).
- Screens affected: `AdaptiveAppShell`, `SevaHomeScreen`, `ImDashboardScreen`.
- Tests added or changed: Updated IM destination expectations in `test/widget_test.dart`; verified `test/widget_test.dart`, `test/seva_test.dart`, and `test/im_test.dart` (`30/30` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/core/router/adaptive_shell.dart`, `lib/features/im/presentation/im_dashboard_screen.dart`, `lib/features/seva/presentation/seva_home_screen.dart`, `test/widget_test.dart`, `docs/APP_CHANGES.md`.

### APP-024 - Move IM Appointment to Profile -> Account -> Role screen   (2026-12-31)
- What changed: Extracted `ImAppointmentSection` into a standalone full-screen `ImRoleScreen` (`/im/role`), added a `Role` row (`trailingText: 'IM Appointment'`) inside `ProfileScreen` → `Account` (visible only when `profile.isIm == true`), and removed `ImSection.appointment` from `ImDashboardScreen` so the IM pill bar now has 3 clean daily tabs (`Verify | Shortages | Catalogue`).
- Why: Separate rare role-management actions (`Resign`, `Terminate`, `Appoint New IM`) from daily Seva management tasks and prevent accidental taps.
- Endpoints used: None.
- Screens affected: `ImDashboardScreen`, new `ImRoleScreen` (`/im/role`), `ProfileScreen`.
- Tests added or changed: Updated `test/im_test.dart` and `test/widget_test.dart` (`27/27` passed across `im_test`, `profile_test`, and `widget_test` with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/core/router/app_routes.dart`, `lib/core/router/app_router.dart`, `lib/features/im/presentation/im_controller.dart`, `lib/features/im/presentation/im_dashboard_screen.dart`, `lib/features/profile/presentation/profile_screen.dart`, `test/im_test.dart`, `test/widget_test.dart`, `docs/APP_CHANGES.md`.

### APP-023 - Make IM Shortages list interactive with Assign picker   (2026-12-31)
- What changed: Converted `_ImShortagesSection` in `ImDashboardScreen` into compact tappable rows with a subtle `Assign` indicator. Tapping any unfilled shortage opens `showImAssignSevaSheet` (same searchable resident picker used in the Seva Roster) and refreshes both `Shortages` and the `Seva Roster`.
- Why: Allow IMs to resolve unfilled Sevas directly from either the `Shortages` tab or the `Seva` Roster.
- Endpoints used: Existing `POST /api/v1/im/seva/assignments`.
- Screens affected: `ImDashboardScreen` (`Shortages` tab).
- Tests added or changed: Verified `test/im_test.dart` (`6/6` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/im/presentation/im_dashboard_screen.dart`, `docs/APP_CHANGES.md`.

### APP-022 - Move IM Seva assignment into Seva Roster with resident picker sheet   (2026-12-30)
- What changed: Added `showImAssignSevaSheet` (searchable resident devotee picker with optional frequency-limit override + mandatory audit reason, refreshing the Seva Roster on success). Updated `SevaHomeScreen` to show the Roster directly for IM users (like Preachers) and updated `SevaDayDetailPane` to render `+ Assign` on open future slots for IM users. Removed the redundant `Assign` tab from `ImDashboardScreen` / `ImSection` so the IM pill bar now has 4 clean tabs (`Verify | Shortages | Catalogue | Role`). Hid duplicate `Seva Exempt (Active IM)` banner when embedded under the Roster week strip.
- Why: Let the IM assign open Seva slots right where they see them instead of typing raw devotee IDs on a separate tab.
- Endpoints used: Existing `POST /api/v1/im/seva/assignments`.
- Screens affected: `SevaHomeScreen`, `SevaDayDetailPane`, `ImDashboardScreen`, new `ImAssignSevaSheet`.
- Tests added or changed: Updated `test/im_test.dart` tab expectations; verified `test/im_test.dart` and `test/seva_test.dart` (`14/14` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/im/presentation/im_assign_seva_sheet.dart`, `lib/features/im/presentation/im_controller.dart`, `lib/features/im/presentation/im_dashboard_screen.dart`, `lib/features/seva/presentation/seva_home_screen.dart`, `lib/features/seva/presentation/seva_day_detail_screen.dart`, `test/im_test.dart`, `docs/APP_CHANGES.md`.

### APP-021 - Sliding pill tabs in Preacher, Ranks, IM and compact completion reports   (2026-12-30)
- What changed: Applied `AppSlidingPillTabs` across `PreacherDashboardScreen` (`Monitoring | Registrations | Requests`, `All | Counselees | Residents | Both`, `All | <groups>`), `LeaderboardsScreen` group selector, and `ImDashboardScreen` (`Verify | Short | Sevas | Assign | IM`). Removed the `Show Full Rankings` switch and defaulted `showFullRankings = true` for preachers. Redesigned IM Pending Completion Reports into compact rows showing `sevaName`, `devoteeName`, reported timestamp, status chip, and side-by-side `Verify` / `Reject` buttons.
- Why: Complete `AppSlidingPillTabs` consistency across all roles, show full rankings by default for preachers, and make IM completion reports compact and clear about who reported which seva.
- Endpoints used: None (matches `SevaCompletion.assignmentId` against `state.assignments`).
- Screens affected: `PreacherDashboardScreen`, `LeaderboardsScreen`, `ImDashboardScreen`.
- Tests added or changed: Updated chip finders & removed toggle expectation in `test/leaderboards_test.dart`, `test/preacher_test.dart`, and `test/im_test.dart` (`15/15` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/preacher/presentation/preacher_dashboard_screen.dart`, `lib/features/leaderboards/presentation/leaderboards_screen.dart`, `lib/features/leaderboards/presentation/leaderboard_controller.dart`, `lib/features/im/presentation/im_dashboard_screen.dart`, `test/leaderboards_test.dart`, `test/preacher_test.dart`, `test/im_test.dart`, `docs/APP_CHANGES.md`.

### APP-020 - Native 1:1 PageView day swipe in Sadhana Log   (2026-12-30)
- What changed: Replaced `GestureDetector(onHorizontalDragEnd)` + `AnimatedSwitcher` in `SadhanaQuickEntryScreen` with a native `PageView.builder` (`PageScrollPhysics`, capped strictly at Today IST). Days now track the user's finger 1:1 with natural spring momentum, and tapping week strip days or week arrows smoothly animates the `PageController` (`300 ms`, `easeOutCubic`).
- Why: The previous gesture-end switcher did not move under the user's finger and could be swallowed by inner scroll/input widgets.
- Endpoints used: None.
- Screens affected: `SadhanaQuickEntryScreen` (`/sadhana/log`).
- Tests added or changed: Verified `test/sadhana_test.dart` (`3/3` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/sadhana/presentation/sadhana_quick_entry_screen.dart`, `docs/APP_CHANGES.md`.

### APP-019 - Clean grouped-settings Profile layout   (2026-12-30)
- What changed: Redesigned `ProfileScreen`'s Overview tab into clean grouped settings cards (`Account` with `Edit Profile`, `Change Photo`, `Change Mobile`, `Notifications` arrow rows; `Preferences` with `Daily 9 PM IST Sadhana Reminder` switch and `Theme` using `AppSlidingPillTabs<ThemeMode>` for `System | Light | Dark`). Replaced the verbose read-only notice with a compact `Residence Status (Read-Only)` card, keeping every callback and overflow-free layout on `320 dp @ 2.0×`.
- Why: Match the clean, calm grouped-settings Profile reference layout.
- Endpoints used: None.
- Screens affected: `ProfileScreen`.
- Tests added or changed: Verified `test/profile_test.dart` and `test/users_counsellor_test.dart` (`10/10` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/profile/presentation/profile_screen.dart`, `docs/APP_CHANGES.md`.

### APP-018 - Active date pill highlight and directional day-swipe slide in Sadhana Log   (2026-12-30)
- What changed: Added an optional `selectedDate` parameter to `AppWeekStrip` rendering an animated rounded highlight pill (`colorScheme.primary` border + soft tint + bold label) around the currently viewed day. Passed `selectedDate: _selectedDate` in `SadhanaQuickEntryScreen` and upgraded its day switcher to a clipped directional `SlideTransition` + `FadeTransition` (`±0.45`, `260 ms`, `easeOutCubic`) matching the Seva Roster swipe cue.
- Why: Make it unmistakable which date is being viewed in the Sadhana filling strip and give clear visual feedback when swiping between days.
- Endpoints used: None.
- Screens affected: `SadhanaQuickEntryScreen` (`/sadhana/log`), `AppWeekStrip`.
- Tests added or changed: Verified `test/sadhana_test.dart` (`3/3` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/shared/widgets/app_week_strip.dart`, `lib/features/sadhana/presentation/sadhana_quick_entry_screen.dart`, `docs/APP_CHANGES.md`.

### APP-017 - Capsule gradient bars and single-line labels in Weekly Performance   (2026-12-30)
- What changed: Upgraded `WeeklyPerformanceBarChart` to match the sleek rounded capsule-gradient style used in category analysis (sky-blue gradient for locked weeks, warm gold gradient for current `Now` week, soft pill track, and baseline hairline). Added horizontal scrolling with fixed `40 dp` column width when showing >6 weeks and `maxLines: 1, softWrap: false` so `W10`, `W11`, and `Now` never wrap onto two lines.
- Why: Keep all bar charts visually cohesive and prevent multi-character week labels from wrapping.
- Endpoints used: None.
- Screens affected: `SadhanaAnalyticsScreen` (`Weekly Performance` chart).
- Tests added or changed: Verified `test/features/sadhana/sadhana_analytics_test.dart` (`3/3` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/sadhana/presentation/widgets/sadhana_analytics_charts.dart`, `docs/APP_CHANGES.md`.

### APP-016 - Independent Activity Performance period tabs and dynamic mock values   (2026-12-30)
- What changed: Added an independent `AppSlidingPillTabs<AnalyticsPeriod>` (`1W | 1M | 3M | 6M`) and `AppSlidingPillTabs<_ActivitySort>` (`Highest | Lowest | Improved | Irregular`) with a clear active-period subtitle inside the `Activity Performance` section of `SadhanaAnalyticsScreen`. Updated `MockSadhanaAnalyticsRepository` so activity values, labels (`avg`, `min/wk`, `hrs/wk`, `days`, `weeks`), target progress, and distributions scale dynamically with the selected period.
- Why: Make the Activity Performance window explicit, independently switchable, and visibly responsive in mock preview builds.
- Endpoints used: Existing `GET /sadhana/me/analytics` & `GET /preacher/devotees/{id}/analytics`.
- Screens affected: `SadhanaAnalyticsScreen`.
- Tests added or changed: Verified `test/features/sadhana/sadhana_analytics_test.dart` (`3/3` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/sadhana/presentation/sadhana_analytics_screen.dart`, `lib/features/sadhana/data/mock_sadhana_analytics_repository.dart`, `docs/APP_CHANGES.md`.

### APP-015 - Fix tab-switch red-screen crash and add friendly error fallback   (2026-12-30)
- What changed: Replaced synchronous `setState` inside `AdaptiveAppShell`'s `NotificationListener<ScrollNotification>` with a `ValueNotifier<bool>` updated via `SchedulerBinding.instance.addPostFrameCallback`, scoping rebuilds strictly to the `AppBar` via `ValueListenableBuilder<bool>`. Added a calm, plain-English `ErrorWidget.builder` fallback in `main.dart` replacing Flutter's red assertion screen.
- Why: Calling `setState` inside scroll notifications fired mid-layout during `StatefulShellRoute` tab switches, throwing `_dependents.isEmpty` and `_elements.contains(element)` assertions.
- Endpoints used: None.
- Screens affected: `AdaptiveAppShell` (all tabs), global `ErrorWidget.builder`.
- Tests added or changed: Verified `widget_test.dart`, `seva_test.dart`, `leaderboards_test.dart`, and `profile_test.dart` (`34/34` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/core/router/adaptive_shell.dart`, `lib/main.dart`, `docs/APP_CHANGES.md`.

### APP-014 - Strava-inspired cardless layout, sliding pill tabs, frosted auth, and polish fixes   (2026-12-30)
- What changed: Rebuilt `SadhanaAnalyticsScreen` and `SevaHomeScreen` with full-bleed edge-to-edge hero artwork behind a scroll-aware `AdaptiveAppShell` top bar (transparent at top, solid with hairline once scrolled past `40 dp`). Added reusable `AppSlidingPillTabs` across Sadhana (`1W/1M/3M/6M` & `Rings/Heatmap`), Seva (`My Sevas/Catalogue/Roster`), Profile (`Overview/Requests/History`), Ranks (`My Group/Combined`, `Weekly/Monthly`, `Percentage/Consistency`), Welcome Back, Preacher Devotee Profile, and Sadhana Report. Restyled `LoginScreen` and `RegistrationScreen` with blurred `SpiritualAuthBackdrop`, centered lotus emblem, and frosted glass containers. Upgraded `AppProgressBar` (`heightFactor: 1.0` + soft dark glow), `RawDistributionHistogram` (rounded sky-blue capsule gradient bars), added `SliceTrendLineChart`, simplified slice copy, moved Daily Calendar caption cleanly below the semicircle arc, converted Locked Weeks / Monthly History in `SadhanaReportScreen` to aligned color-coded tables, fixed stale capacity-1 `Book` button in `SevaDayDetailPane`, removed duplicate `Ongoing` banner, and added `padding: EdgeInsets.zero` to all 17 `shrinkWrap: true` lists across all roles.
- Why: Deliver a clean, cohesive, Strava × Kathā Sindhu spiritual UI and eliminate layout/overlap/capacity bugs reported on device.
- Endpoints used: None (confirmed `LeaderboardEntry` in `api-contract/openapi.yaml` has no `profilePhotoUrl` field).
- Screens affected: `AdaptiveAppShell`, `LoginScreen`, `RegistrationScreen`, `SadhanaAnalyticsScreen`, `SadhanaReportScreen`, `SadhanaRingCalendar`, `SevaHomeScreen`, `SevaDayDetailPane`, `LeaderboardsScreen`, `ProfileScreen`, `WelcomeBackScreen`, `PreacherDevoteeProfileScreen`, `PreacherDashboardScreen`, `ImDashboardScreen`, `NotificationsScreen`.
- Tests added or changed: Updated finders/assertions in `test/auth_test.dart`, `test/leaderboards_test.dart`, `test/seva_test.dart`, `test/widget_test.dart`; full suite `131/131` passed with `--dart-define=USE_MOCK=true`.
- Files changed: `lib/core/router/adaptive_shell.dart`, `lib/core/theme/spiritual_artwork.dart`, `lib/features/auth/presentation/login_screen.dart`, `lib/features/comeback/presentation/welcome_back_screen.dart`, `lib/features/im/presentation/im_dashboard_screen.dart`, `lib/features/leaderboards/presentation/leaderboards_screen.dart`, `lib/features/notifications/presentation/notifications_screen.dart`, `lib/features/preacher/presentation/preacher_dashboard_screen.dart`, `lib/features/preacher/presentation/preacher_devotee_profile_screen.dart`, `lib/features/profile/presentation/devotee_requests_card.dart`, `lib/features/profile/presentation/profile_screen.dart`, `lib/features/registration/presentation/registration_screen.dart`, `lib/features/sadhana/presentation/sadhana_analytics_screen.dart`, `lib/features/sadhana/presentation/sadhana_report_screen.dart`, `lib/features/sadhana/presentation/widgets/sadhana_analytics_charts.dart`, `lib/features/sadhana/presentation/widgets/sadhana_ring_calendar.dart`, `lib/features/seva/presentation/seva_day_detail_screen.dart`, `lib/features/seva/presentation/seva_home_screen.dart`, `lib/shared/widgets/app_progress_bar.dart`, `lib/shared/widgets/app_sliding_pill_tabs.dart`, `test/auth_test.dart`, `test/leaderboards_test.dart`, `test/seva_test.dart`, `test/widget_test.dart`, `docs/APP_CHANGES.md`.

### APP-013 - Integrate 4 spiritual artwork images and sunrise splash overlay   (2026-12-30)
- What changed: Added all 4 user-supplied devotional images to `assets/images/` (`spiritual_splash.jpg`, `spiritual_home_hero.jpg`, `spiritual_welcome_back.jpg`, `spiritual_seva_header.jpg`), added an optional `alignment` parameter on `SpiritualHeroBackdrop`, wired the hero banners onto `SadhanaAnalyticsScreen`, `SevaHomeScreen`, and `WelcomeBackScreen`, and added a cancellable 1.6s fading splash overlay in `main.dart` (`showSplash: true` strictly in `main()`).
- Why: Replace gradient placeholders with authentic ISKCON devotional artwork.
- Endpoints used: None.
- Screens affected: App launch splash, `SadhanaAnalyticsScreen`, `SevaHomeScreen`, `WelcomeBackScreen`.
- Tests added or changed: Full suite `131/131` passed with `--dart-define=USE_MOCK=true`.
- Files changed: `assets/images/spiritual_splash.jpg`, `assets/images/spiritual_home_hero.jpg`, `assets/images/spiritual_welcome_back.jpg`, `assets/images/spiritual_seva_header.jpg`, `lib/core/theme/spiritual_artwork.dart`, `lib/features/comeback/presentation/welcome_back_screen.dart`, `lib/features/sadhana/presentation/sadhana_analytics_screen.dart`, `lib/features/seva/presentation/seva_home_screen.dart`, `lib/main.dart`, `docs/APP_CHANGES.md`.

### APP-012 - Kathā Sindhu dual spiritual theme, artwork placeholders, and per-screen Tour   (2026-12-30)
- What changed: Updated `AppPalette` to a serene Kathā Sindhu-inspired dual palette (*Kathā Night* deep midnight indigo `#07111F` + luminous gold `#F2B84B` dark mode, and *Morning Sky* misty blue `#F2F6FB` + peacock indigo `#1A4F7A` + temple gold light mode). Added `SpiritualArtworkSlot` + `SpiritualHeroBackdrop` gradient placeholders for dropping in future photos without touching screens, added a one-tap sun/moon Dark/Light toggle inside the Profile header card, and added a contextual skippable per-screen Tour (`?` icon right next to the notification bell in `AdaptiveAppShell`).
- Why: Give the app a warm, serene spiritual aesthetic matching the Kathā Sindhu reference video with easy Dark/Light switching and on-demand per-screen guidance.
- Endpoints used: None.
- Screens affected: Global theme (`AppPalette`), `AdaptiveAppShell`, `ProfileScreen`, `WelcomeBackScreen`.
- Tests added or changed: `test/features/theme/katha_theme_and_tour_test.dart` (`3/3` passed; full suite `131/131` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/core/theme/app_colors.dart`, `lib/core/theme/spiritual_artwork.dart`, `lib/shared/widgets/screen_tour_overlay.dart`, `lib/core/router/adaptive_shell.dart`, `lib/features/profile/presentation/profile_screen.dart`, `lib/features/comeback/presentation/welcome_back_screen.dart`, `test/features/theme/katha_theme_and_tour_test.dart`, `docs/APP_CHANGES.md`.

### APP-011 - Comeback Mechanism Welcome Back screen and Journey card   (2026-12-30)
- What changed: Added the Flutter Comeback Mechanism module (`ComebackStatusData`, `ComebackStartMode`, `ComebackRepository` with mock and Dio implementations, `WelcomeBackScreen`, and `ComebackJourneyCard`), wired `/comeback/welcome` in the router, and rendered `ComebackJourneyCard` on the devotee's `SadhanaAnalyticsScreen` while a 7-day comeback journey is in progress. All copy is compassionate with zero red/warning indicators, preserves historical stats, creates no backlog, and uses scripture reference citations only (`BG 2.40`, `BG 6.40`, `BG 9.31`, `NOI 3`, `SB 1.2.6`).
- Why: Make returning after inactivity welcoming and simple without changing existing scoring, locking, partial-save, streak, or leaderboard rules.
- Endpoints used: `GET /comeback/status`, `POST /comeback/welcome-shown`, `POST /comeback/welcome-dismissed`, `POST /comeback/start`.
- Screens affected: `WelcomeBackScreen` (`/comeback/welcome`), `SadhanaAnalyticsScreen`.
- Tests added or changed: `test/features/comeback/comeback_test.dart` (`4/4` passed; full suite `128/128` passed with `--dart-define=USE_MOCK=true`).
- Files changed: `lib/features/comeback/domain/comeback_models.dart`, `lib/features/comeback/data/comeback_repository.dart`, `lib/features/comeback/presentation/welcome_back_screen.dart`, `lib/features/comeback/presentation/comeback_journey_card.dart`, `lib/core/router/app_routes.dart`, `lib/core/router/app_router.dart`, `lib/features/sadhana/presentation/sadhana_analytics_screen.dart`, `test/features/comeback/comeback_test.dart`, `docs/APP_CHANGES.md`.

### APP-004 - Directional slide transition and haptic tick for Roster day swipe   (2026-12-28)
- What changed: Added a directional `SlideTransition` + `FadeTransition` (260ms, `easeOutCubic`/`easeInCubic`) clipped inside `ClipRect` when switching days in the Seva Roster, sliding left/right according to travel direction, plus `HapticFeedback.selectionClick()`.
- Why: The previous fade-only `AnimatedSwitcher` gave no directional cue that the user had swiped onto a new day.
- Endpoints / schemas / error codes: None.
- Screens affected: Seva Roster tab (`SevaHomeScreen`).
- Tests added or changed: Verified `test/seva_test.dart` (`8/8` passed).
- Files changed: `lib/features/seva/presentation/seva_home_screen.dart`, `docs/APP_CHANGES.md`.

### APP-003 - Hide Book on past/closed dates, add This week chip, sort My Sevas   (2026-12-28)
- What changed: Hid `Book`/`Open` chips on past IST dates and locked weeks in `SevaDayDetailPane` (showing only devotee names or `No devotees recorded`). Added a compact `This week` `ActionChip` in `_RosterWeekSection` whenever viewing a week other than the current IST week. Sorted `My Sevas` chronologically by `assignmentDate` ascending (Mon→Sun) instead of booking order.
- Why: Past weeks misleadingly showed `Book` buttons that failed on tap; browsing far-away weeks had no quick return to the current week; `My Sevas` appeared in arbitrary booking order.
- Endpoints / schemas / error codes: None (uses existing `serverClockProvider`, `weekStatus`, `roster`, and `assignments`).
- Screens affected: Seva tab (`SevaHomeScreen`, `SevaDayDetailPane`).
- Tests added or changed: Added test coverage in `test/seva_test.dart`.
- Files changed: `lib/features/seva/presentation/seva_day_detail_screen.dart`, `lib/features/seva/presentation/seva_home_screen.dart`, `test/seva_test.dart`, `docs/APP_CHANGES.md`.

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
