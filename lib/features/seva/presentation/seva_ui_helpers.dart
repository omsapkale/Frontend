import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/seva_dtos.dart';
import '../domain/seva_models.dart';
import 'seva_controller.dart';

final DateFormat _cardDateFmt = DateFormat('EEE d MMM');
final DateFormat _dayTitleFmt = DateFormat('EEEE, d MMM');

/// Returns `"Mon 21 Dec"` for concise 3-line list cards.
String formatSevaCardDate(DateTime date) => _cardDateFmt.format(date);

/// Returns `"Mon 21 Dec - Morning"`.
String formatSevaCardDateAndSlot(DateTime date, String slotName) =>
    '${formatSevaCardDate(date)} - $slotName';

/// Returns `"Monday, 21 Dec"` for Day Detail headers.
String formatSevaDayTitle(DateTime date) => _dayTitleFmt.format(date);

/// Grouped day-roster row derived strictly from loaded [WeeklySevaRoster] and
/// [SevaSlot] metadata (never guessing missing capacity).
class SevaRosterDayGroup {
  const SevaRosterDayGroup({
    required this.sevaId,
    required this.sevaName,
    required this.slot,
    required this.assignments,
    required this.capacityKnown,
    required this.openCount,
  });

  final String sevaId;
  final String sevaName;
  final SevaSlot slot;
  final List<SevaAssignment> assignments;

  /// True only when both `slot.capacity` and `slot.assignedCount` exist.
  final bool capacityKnown;

  /// Number of open position chips (`null` when [capacityKnown] is false).
  final int? openCount;
}

/// Checks whether [date] falls inside the currently loaded [roster] week.
bool isDateInLoadedRoster(DateTime date, WeeklySevaRoster? roster) {
  if (roster == null) return false;
  final normDate = DateTime(date.year, date.month, date.day);
  final normStart = AppDateTimeUtils.weekStartMonday(roster.weekStartDate);
  final normEnd = normStart.add(const Duration(days: 6));
  return !normDate.isBefore(normStart) && !normDate.isAfter(normEnd);
}

/// Groups a single day's roster entries by `(sevaId, slotId)` preserving the
/// order returned by the existing provider. Returns `null` when that date's
/// roster week is not loaded.
List<SevaRosterDayGroup>? buildRosterDayGroups({
  required DateTime date,
  required WeeklySevaRoster? roster,
  required List<SevaSlot> slots,
}) {
  if (!isDateInLoadedRoster(date, roster)) return null;

  final slotById = <String, SevaSlot>{
    for (final s in slots) s.id: s,
  };

  final grouped = <String, List<SevaAssignment>>{};
  for (final assignment in roster!.assignments) {
    final aDate = assignment.assignmentDate;
    if (aDate.year != date.year ||
        aDate.month != date.month ||
        aDate.day != date.day) {
      continue;
    }
    final key = '${assignment.sevaId}::${assignment.slot.id}';
    grouped.putIfAbsent(key, () => <SevaAssignment>[]).add(assignment);
  }

  final groups = <SevaRosterDayGroup>[];
  for (final list in grouped.values) {
    final first = list.first;
    final slot = slotById[first.slot.id] ?? first.slot;
    final capacityKnown = slot.capacity != null && slot.assignedCount != null;
    final openCount = capacityKnown
        ? (slot.capacity! - list.length).clamp(0, slot.capacity!)
        : null;
    groups.add(
      SevaRosterDayGroup(
        sevaId: first.sevaId,
        sevaName: first.sevaName,
        slot: slot,
        assignments: list,
        capacityKnown: capacityKnown,
        openCount: openCount,
      ),
    );
  }
  return groups;
}

/// Builds non-colour calendar markers strictly for dates inside the loaded
/// roster week. Dates outside the loaded week or with unknown capacities are
/// intentionally omitted so nothing is guessed.
Map<String, AppCalendarDayMarker> buildSevaCalendarMarkers({
  required BuildContext context,
  required WeeklySevaRoster? roster,
  required List<SevaSlot> slots,
}) {
  if (roster == null) return const <String, AppCalendarDayMarker>{};

  final accents = context.accentColors;
  final muted = context.colorScheme.onSurfaceVariant;
  final markers = <String, AppCalendarDayMarker>{};
  final start = AppDateTimeUtils.weekStartMonday(roster.weekStartDate);

  for (var i = 0; i < 7; i++) {
    final date = start.add(Duration(days: i));
    final key = AppDateTimeUtils.formatDateForApi(date);
    final groups = buildRosterDayGroups(
      date: date,
      roster: roster,
      slots: slots,
    );
    if (groups == null) continue;

    if (groups.isEmpty) {
      markers[key] = AppCalendarDayMarker(
        icon: Icons.remove_rounded,
        color: muted,
        label: 'no Seva scheduled',
      );
      continue;
    }

    var anyKnown = false;
    var totalOpen = 0;
    for (final g in groups) {
      if (g.capacityKnown && g.openCount != null) {
        anyKnown = true;
        totalOpen += g.openCount!;
      }
    }
    if (!anyKnown) continue;

    if (totalOpen > 0) {
      markers[key] = AppCalendarDayMarker(
        icon: Icons.add_circle_outline,
        color: accents.blue.foreground,
        label: '$totalOpen open slot${totalOpen == 1 ? '' : 's'}',
      );
    } else {
      markers[key] = AppCalendarDayMarker(
        icon: Icons.check_circle_outline,
        color: accents.green.foreground,
        label: 'fully filled',
      );
    }
  }
  return markers;
}

/// Shared status chip styles for requests, assignments, and completions.
(AppStatusTone, IconData) sevaRequestChipStyle(SevaRequestStatus status) =>
    switch (status) {
      SevaRequestStatus.pending => (
          AppStatusTone.warning,
          Icons.hourglass_top_outlined,
        ),
      SevaRequestStatus.assigned => (
          AppStatusTone.success,
          Icons.check_circle_outline,
        ),
      SevaRequestStatus.alternativeSevaAssigned => (
          AppStatusTone.info,
          Icons.swap_horiz_outlined,
        ),
      SevaRequestStatus.rejected => (
          AppStatusTone.error,
          Icons.cancel_outlined,
        ),
      SevaRequestStatus.withdrawn => (
          AppStatusTone.neutral,
          Icons.remove_circle_outline,
        ),
    };

(AppStatusTone, IconData) sevaAssignmentChipStyle(
  SevaAssignmentStatus status,
) =>
    switch (status) {
      SevaAssignmentStatus.assigned => (
          AppStatusTone.info,
          Icons.event_available_outlined,
        ),
      SevaAssignmentStatus.completedReported => (
          AppStatusTone.warning,
          Icons.hourglass_top_outlined,
        ),
      SevaAssignmentStatus.verified => (
          AppStatusTone.success,
          Icons.verified_outlined,
        ),
      SevaAssignmentStatus.rejected => (
          AppStatusTone.error,
          Icons.error_outline,
        ),
      SevaAssignmentStatus.cancelled => (
          AppStatusTone.neutral,
          Icons.block_outlined,
        ),
    };

(AppStatusTone, IconData) sevaVerificationChipStyle(
  SevaVerificationStatus status,
) =>
    switch (status) {
      SevaVerificationStatus.notReported => (
          AppStatusTone.neutral,
          Icons.radio_button_unchecked,
        ),
      SevaVerificationStatus.awaitingVerification => (
          AppStatusTone.warning,
          Icons.hourglass_top_outlined,
        ),
      SevaVerificationStatus.verified => (
          AppStatusTone.success,
          Icons.verified_outlined,
        ),
      SevaVerificationStatus.rejected => (
          AppStatusTone.error,
          Icons.cancel_outlined,
        ),
      SevaVerificationStatus.lateAwaitingVerification => (
          AppStatusTone.warning,
          Icons.schedule_send_outlined,
        ),
      SevaVerificationStatus.lateVerified => (
          AppStatusTone.success,
          Icons.check_circle_outline,
        ),
      SevaVerificationStatus.lateRejected => (
          AppStatusTone.error,
          Icons.error_outline,
        ),
    };

/// Reusable exempt/paused status banner for IM and Temporarily Inactive users.
class SevaStatusBanner extends StatelessWidget {
  const SevaStatusBanner({
    super.key,
    required this.chipLabel,
    required this.tone,
    required this.icon,
    required this.message,
  });

  final String chipLabel;
  final AppStatusTone tone;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final accent = tone == AppStatusTone.warning
        ? context.accentColors.yellow
        : context.accentColors.blue;
    return AppBentoCard(
      accent: accent,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppStatusChip(
            label: chipLabel,
            tone: tone,
            icon: icon,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable icon + text row for detail screens and sheets.
class SevaMetadataRow extends StatelessWidget {
  const SevaMetadataRow({
    super.key,
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: context.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Placeholder for server-authoritative week/request-window banner.
///
/// TODO(API-PROPOSAL-4): Populate from
/// `GET /api/v1/seva/weeks/{weekStartDate}/status` once approved in
/// `openapi.yaml`. Until then, render nothing so the app never hardcodes
/// Saturday/Sunday request windows.
class SevaWeekStatusBannerPlaceholder extends StatelessWidget {
  const SevaWeekStatusBannerPlaceholder({
    super.key,
    required this.weekStartDate,
  });

  final DateTime weekStartDate;

  @override
  Widget build(BuildContext context) {
    // TODO(API-PROPOSAL-4): Render UPCOMING / REQUESTS_OPEN / ONGOING / LOCKED
    // banner with IST deadlines from backend response.
    return const SizedBox.shrink();
  }
}

/// Shared confirmation dialog and mutation for withdrawing a pending request.
Future<bool> confirmWithdrawSevaRequest({
  required BuildContext context,
  required WidgetRef ref,
  required SevaRequest request,
}) async {
  final confirmed = await showAppConfirmationDialog(
    context: context,
    title: 'Withdraw Seva request?',
    message:
        'Your pending request for ${request.sevaName} on '
        '${AppDateTimeUtils.formatDateFriendly(request.requestedDate)} will be '
        'marked as Withdrawn. You can submit a new request later.',
    confirmLabel: 'Withdraw',
    cancelLabel: 'Keep Request',
    isDestructive: true,
  );
  if (!confirmed || !context.mounted) return false;

  final result = await ref
      .read(sevaControllerProvider.notifier)
      .withdrawRequest(request.id);
  if (!context.mounted) return false;

  switch (result) {
    case SevaSuccess():
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seva request withdrawn.')),
      );
      return true;
    case SevaError(:final failure):
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
      return false;
  }
}

/// Opens the existing Seva request sheet (create, edit, or prefilled from an
/// Open slot chip in Day Detail).
Future<void> showSevaRequestSheet({
  required BuildContext context,
  required WidgetRef ref,
  required List<SevaCatalogueItem> catalogue,
  required List<SevaSlot> slots,
  SevaRequest? existing,
  String? initialSevaId,
  String? initialSlotId,
  DateTime? initialDate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _SevaRequestSheet(
      catalogue: catalogue.where((c) => c.active).toList(growable: false),
      slots: slots.where((s) => s.active).toList(growable: false),
      existing: existing,
      initialSevaId: initialSevaId,
      initialSlotId: initialSlotId,
      initialDate: initialDate,
    ),
  );
}

class _SevaRequestSheet extends ConsumerStatefulWidget {
  const _SevaRequestSheet({
    required this.catalogue,
    required this.slots,
    this.existing,
    this.initialSevaId,
    this.initialSlotId,
    this.initialDate,
  });

  final List<SevaCatalogueItem> catalogue;
  final List<SevaSlot> slots;
  final SevaRequest? existing;
  final String? initialSevaId;
  final String? initialSlotId;
  final DateTime? initialDate;

  @override
  ConsumerState<_SevaRequestSheet> createState() => _SevaRequestSheetState();
}

class _SevaRequestSheetState extends ConsumerState<_SevaRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _remarksController;
  String? _selectedSevaId;
  String? _selectedSlotId;
  late DateTime _selectedDate;
  String? _submitError;
  Map<String, String> _fieldErrors = const <String, String>{};
  bool _isSubmitting = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final preferredSevaId = existing?.sevaId ?? widget.initialSevaId;
    final hasPreferredSeva = preferredSevaId != null &&
        widget.catalogue.any((c) => c.id == preferredSevaId);
    _selectedSevaId = hasPreferredSeva
        ? preferredSevaId
        : (widget.catalogue.isNotEmpty ? widget.catalogue.first.id : null);

    final preferredSlotId = existing?.slotId ?? widget.initialSlotId;
    final hasPreferredSlot = preferredSlotId != null &&
        widget.slots.any((s) => s.id == preferredSlotId);
    _selectedSlotId = hasPreferredSlot
        ? preferredSlotId
        : (widget.slots.isNotEmpty ? widget.slots.first.id : null);

    _selectedDate = existing?.requestedDate ??
        widget.initialDate ??
        AppDateTimeUtils.todayIstDate();
    _remarksController = TextEditingController(text: existing?.remarks ?? '');
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = AppDateTimeUtils.todayIstDate();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(today) ? today : _selectedDate,
      firstDate: today.subtract(const Duration(days: 7)),
      lastDate: today.add(const Duration(days: 60)),
      helpText: 'Select Seva Date (IST)',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _submitError = null;
      _fieldErrors = const <String, String>{};
    });
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSevaId == null || _selectedSlotId == null) {
      setState(() => _submitError = 'Please select both a Seva and a slot.');
      return;
    }

    setState(() => _isSubmitting = true);
    final controller = ref.read(sevaControllerProvider.notifier);
    final remarks = _remarksController.text.trim();

    final SevaResult<SevaRequest> result;
    if (_isEditing) {
      result = await controller.updateRequest(
        widget.existing!.id,
        SevaRequestUpdateDto(
          sevaId: _selectedSevaId,
          slotId: _selectedSlotId,
          requestedDate: _selectedDate,
          remarks: remarks,
        ),
      );
    } else {
      result = await controller.createRequest(
        SevaRequestCreateDto(
          sevaId: _selectedSevaId!,
          slotId: _selectedSlotId!,
          requestedDate: _selectedDate,
          remarks: remarks.isEmpty ? null : remarks,
        ),
      );
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case SevaSuccess():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Seva request updated.'
                  : 'Seva request submitted for IM review.',
            ),
          ),
        );
      case SevaError(:final failure):
        setState(() {
          _submitError = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? 'Edit Seva Request' : 'New Seva Request',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Choose your preferred Seva, slot, and date. Final allocation '
                'is decided by the IM.',
                style: textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _selectedSevaId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Seva *',
                  errorText: _fieldErrors['sevaId'],
                ),
                items: [
                  for (final item in widget.catalogue)
                    DropdownMenuItem<String>(
                      value: item.id,
                      child: Text(
                        item.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _selectedSevaId = val),
                validator: (val) =>
                    val == null ? 'Please select a Seva.' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _selectedSlotId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Slot *',
                  errorText: _fieldErrors['slotId'],
                ),
                items: [
                  for (final slot in widget.slots)
                    DropdownMenuItem<String>(
                      value: slot.id,
                      child: Text(
                        slot.vacantCount != null
                            ? '${slot.name} (${slot.startTime}–${slot.endTime}) • ${slot.vacantCount} vacant'
                            : '${slot.name} (${slot.startTime}–${slot.endTime})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _selectedSlotId = val),
                validator: (val) =>
                    val == null ? 'Please select a slot.' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppSecondaryButton(
                label:
                    'Date: ${AppDateTimeUtils.formatDayAndShortDate(_selectedDate)} (IST)',
                icon: Icons.calendar_today_outlined,
                onPressed: _isSubmitting ? null : _pickDate,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Remarks (Optional)',
                controller: _remarksController,
                hintText: 'Add timing preference or note for the IM',
                maxLength: 500,
                maxLines: 3,
                minLines: 2,
                enabled: !_isSubmitting,
                errorText: _fieldErrors['remarks'],
                textInputAction: TextInputAction.done,
              ),
              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _submitError!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: _isEditing ? 'Save Changes' : 'Submit Request',
                icon: Icons.send_outlined,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the existing completion report confirmation sheet.
Future<void> showReportCompletionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required SevaAssignment assignment,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _ReportCompletionSheet(assignment: assignment),
  );
}

class _ReportCompletionSheet extends ConsumerStatefulWidget {
  const _ReportCompletionSheet({required this.assignment});

  final SevaAssignment assignment;

  @override
  ConsumerState<_ReportCompletionSheet> createState() =>
      _ReportCompletionSheetState();
}

class _ReportCompletionSheetState
    extends ConsumerState<_ReportCompletionSheet> {
  final _remarksController = TextEditingController();
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final remarks = _remarksController.text.trim();
    final result = await ref
        .read(sevaControllerProvider.notifier)
        .reportCompletion(
          widget.assignment.id,
          SevaCompletionReportRequestDto(
            completed: true,
            remarks: remarks.isEmpty ? null : remarks,
          ),
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case SevaSuccess(:final value):
        Navigator.of(context).pop();
        final isLate = value.verificationStatus ==
            SevaVerificationStatus.lateAwaitingVerification;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isLate
                  ? 'Late completion reported and sent to IM for verification.'
                  : 'Completion reported and sent to IM for verification.',
            ),
          ),
        );
      case SevaError(:final failure):
        setState(() => _submitError = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Report Seva Completion', style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${widget.assignment.sevaName} • '
              '${AppDateTimeUtils.formatDayAndShortDate(widget.assignment.assignmentDate)}',
              style: textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'No photo is required. The IM will review and verify your report.',
              style: textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Remarks (Optional)',
              controller: _remarksController,
              hintText: 'Any note for the IM',
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              enabled: !_isSubmitting,
            ),
            if (_submitError != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _submitError!,
                style: textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'Confirm Completed',
              icon: Icons.check_circle_outline,
              isLoading: _isSubmitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the existing assignment change-request sheet (mandatory reason).
Future<void> showChangeRequestSheet({
  required BuildContext context,
  required WidgetRef ref,
  required SevaAssignment assignment,
  required List<SevaSlot> slots,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _ChangeRequestSheet(
      assignment: assignment,
      slots: slots.where((s) => s.active).toList(growable: false),
    ),
  );
}

class _ChangeRequestSheet extends ConsumerStatefulWidget {
  const _ChangeRequestSheet({
    required this.assignment,
    required this.slots,
  });

  final SevaAssignment assignment;
  final List<SevaSlot> slots;

  @override
  ConsumerState<_ChangeRequestSheet> createState() =>
      _ChangeRequestSheetState();
}

class _ChangeRequestSheetState extends ConsumerState<_ChangeRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  String? _requestedSlotId;
  DateTime? _requestedDate;
  bool _isSubmitting = false;
  String? _submitError;
  Map<String, String> _fieldErrors = const <String, String>{};

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final base = widget.assignment.assignmentDate;
    final today = AppDateTimeUtils.todayIstDate();
    final picked = await showDatePicker(
      context: context,
      initialDate: _requestedDate ?? (base.isBefore(today) ? today : base),
      firstDate: today,
      lastDate: today.add(const Duration(days: 60)),
      helpText: 'Preferred New Date (IST)',
    );
    if (picked != null && mounted) {
      setState(() {
        _requestedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _submitError = null;
      _fieldErrors = const <String, String>{};
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final result = await ref
        .read(sevaControllerProvider.notifier)
        .createChangeRequest(
          widget.assignment.id,
          SevaAssignmentChangeRequestCreateDto(
            requestedSlotId: _requestedSlotId,
            requestedDate: _requestedDate,
            reason: _reasonController.text.trim(),
          ),
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    switch (result) {
      case SevaSuccess():
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Change request sent to IM. Your current Seva stays confirmed until approved.',
            ),
          ),
        );
      case SevaError(:final failure):
        setState(() {
          _submitError = failure.message;
          _fieldErrors = failure.fieldErrors;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Request Assignment Change', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Your confirmed assignment (${widget.assignment.sevaName}) stays '
                'active while the IM reviews this request.',
                style: textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String?>(
                initialValue: _requestedSlotId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Preferred Slot (Optional)',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('No slot preference'),
                  ),
                  for (final slot in widget.slots)
                    DropdownMenuItem<String?>(
                      value: slot.id,
                      child: Text(
                        '${slot.name} (${slot.startTime}–${slot.endTime})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _requestedSlotId = val),
              ),
              const SizedBox(height: AppSpacing.md),
              AppSecondaryButton(
                label: _requestedDate == null
                    ? 'Select Preferred Date (Optional)'
                    : 'Preferred Date: ${AppDateTimeUtils.formatDayAndShortDate(_requestedDate!)} (IST)',
                icon: Icons.calendar_today_outlined,
                onPressed: _isSubmitting ? null : _pickDate,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: 'Reason',
                isRequired: true,
                controller: _reasonController,
                hintText: 'Explain why you need to change this assignment',
                maxLength: 500,
                maxLines: 3,
                minLines: 2,
                enabled: !_isSubmitting,
                errorText: _fieldErrors['reason'],
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'A reason is required to request a change.';
                  }
                  if (trimmed.length < 3) {
                    return 'Reason must be at least 3 characters.';
                  }
                  return null;
                },
              ),
              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _submitError!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'Submit Change Request',
                icon: Icons.send_outlined,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Read-only sheet for historical completions whose parent assignment is not
/// present in the loaded assignment list.
Future<void> showCompletionDetailSheet({
  required BuildContext context,
  required SevaCompletion completion,
  required String title,
  String? assignedDateLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheetContext) {
      final textTheme = sheetContext.textTheme;
      final colorScheme = sheetContext.colorScheme;
      final (tone, icon) =
          sevaVerificationChipStyle(completion.verificationStatus);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(title, style: textTheme.titleLarge),
                AppStatusChip(
                  label: completion.verificationStatus.label,
                  tone: tone,
                  icon: icon,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (assignedDateLabel != null) ...[
              SevaMetadataRow(
                icon: Icons.event_outlined,
                text: 'Assigned: $assignedDateLabel',
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            SevaMetadataRow(
              icon: Icons.access_time_outlined,
              text:
                  'Reported: ${AppDateTimeUtils.formatDateTimeIst(completion.reportedAt)}',
            ),
            if (completion.remarks != null &&
                completion.remarks!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Remarks: ${completion.remarks}',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (completion.isRejected &&
                completion.rejectionReason != null &&
                completion.rejectionReason!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.cardSm),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.feedback_outlined,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'IM Rejection Reason: ${completion.rejectionReason}',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
