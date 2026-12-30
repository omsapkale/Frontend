import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../seva/presentation/seva_controller.dart';
import '../data/im_dtos.dart';
import '../domain/im_models.dart';
import 'im_controller.dart';

/// Opens a sleek, searchable Resident Devotee picker sheet for an IM to
/// assign a specific open Seva slot directly from the Seva Roster.
Future<void> showImAssignSevaSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String sevaId,
  required String sevaName,
  required DateTime date,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ImAssignSevaSheet(
      sevaId: sevaId,
      sevaName: sevaName,
      date: date,
    ),
  );
}

class _ImAssignSevaSheet extends ConsumerStatefulWidget {
  const _ImAssignSevaSheet({
    required this.sevaId,
    required this.sevaName,
    required this.date,
  });

  final String sevaId;
  final String sevaName;
  final DateTime date;

  @override
  ConsumerState<_ImAssignSevaSheet> createState() => _ImAssignSevaSheetState();
}

class _ImAssignSevaSheetState extends ConsumerState<_ImAssignSevaSheet> {
  final _searchCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  String? _selectedDevoteeId;
  bool _overrideLimit = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final imState = ref.read(imControllerProvider);
      if (imState.devotees.isEmpty && !imState.isLoading) {
        ref.read(imControllerProvider.notifier).loadAll();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final devoteeId = _selectedDevoteeId;
    if (devoteeId == null) {
      setState(() => _error = 'Please choose a resident devotee.');
      return;
    }
    final reason = _reasonCtrl.text.trim();
    if (_overrideLimit && reason.length < 3) {
      setState(() => _error = 'Please enter a short audit reason for the override.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });

    final result = await ref
        .read(imControllerProvider.notifier)
        .createAssignment(
          SevaAssignmentCreateRequestDto(
            devoteeId: devoteeId,
            sevaId: widget.sevaId,
            assignmentDate: widget.date,
            overrideFrequencyLimit: _overrideLimit,
            overrideReason: _overrideLimit ? reason : null,
          ),
        );

    if (!mounted) return;
    switch (result) {
      case ImSuccess():
        final weekStart = AppDateTimeUtils.weekStartMonday(widget.date);
        await ref.read(sevaControllerProvider.notifier).loadRosterWeek(weekStart);
        await ref
            .read(sevaControllerProvider.notifier)
            .loadAvailabilityForDate(widget.date);
        if (!mounted) return;
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Assigned ${widget.sevaName} successfully.'),
          ),
        );
      case ImError(:final failure):
        setState(() {
          _submitting = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final imState = ref.watch(imControllerProvider);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final query = _searchCtrl.text.trim().toLowerCase();

    final devotees = imState.devotees.where((d) {
      if (query.isEmpty) return true;
      return d.fullName.toLowerCase().contains(query) ||
          d.uniqueId.toLowerCase().contains(query) ||
          d.groupName.toLowerCase().contains(query);
    }).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Assign ${widget.sevaName}',
                      style: textTheme.titleLarge,
                    ),
                    Text(
                      AppDateTimeUtils.formatDayAndShortDate(widget.date),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: _submitting ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _searchCtrl,
            decoration: const InputDecoration(
              hintText: 'Search resident devotees by name or ID',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: imState.isLoading && imState.devotees.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : devotees.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text(
                            'No resident devotees found.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: devotees.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          thickness: 0.5,
                          color: colorScheme.outlineVariant,
                        ),
                        itemBuilder: (context, index) {
                          final d = devotees[index];
                          final selected = d.id == _selectedDevoteeId;
                          return ListTile(
                            dense: true,
                            selected: selected,
                            enabled: !d.onBreak,
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: selected
                                  ? colorScheme.primary
                                  : colorScheme.surfaceContainerHighest,
                              child: Text(
                                d.fullName.isNotEmpty
                                    ? d.fullName[0].toUpperCase()
                                    : 'D',
                                style: textTheme.labelMedium?.copyWith(
                                  color: selected
                                      ? colorScheme.onPrimary
                                      : colorScheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(
                              d.fullName,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight:
                                    selected ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              '${d.uniqueId} · ${d.groupName}${d.onBreak ? ' · On Break' : ''}',
                              style: textTheme.bodySmall,
                            ),
                            trailing: selected
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: colorScheme.primary,
                                  )
                                : null,
                            onTap: d.onBreak
                                ? null
                                : () => setState(() {
                                      _selectedDevoteeId = d.id;
                                      _error = null;
                                    }),
                          );
                        },
                      ),
          ),
          const SizedBox(height: AppSpacing.xs),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              'Override frequency limit',
              style: textTheme.bodyMedium,
            ),
            subtitle: Text(
              'Requires a short audit reason.',
              style: textTheme.bodySmall,
            ),
            value: _overrideLimit,
            onChanged: _submitting
                ? null
                : (v) => setState(() => _overrideLimit = v),
          ),
          if (_overrideLimit) ...[
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Audit reason',
                hintText: 'e.g. Festival seva coverage needed',
                isDense: true,
              ),
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (_error != null) ...[
            Text(
              _error!,
              style: textTheme.bodySmall?.copyWith(color: colorScheme.error),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          const SizedBox(height: AppSpacing.xs),
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_add_alt_1_rounded),
            label: Text(_submitting ? 'Assigning...' : 'Assign Seva'),
          ),
        ],
      ),
    );
  }
}
