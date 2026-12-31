import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/feature_flags.dart';
import '../../../core/constants/app_tokens.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/models/decision_request.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/centre_transfer_repository.dart';
import '../domain/centre_transfer_models.dart';

/// Preacher-facing pending Centre Transfer approval queue
/// (`GET /centre-transfer-requests/pending` +
/// `POST /centre-transfer-requests/{id}/decision`, mandatory reject reason).
class CentreTransferPendingSection extends ConsumerStatefulWidget {
  const CentreTransferPendingSection({super.key});

  @override
  ConsumerState<CentreTransferPendingSection> createState() =>
      _CentreTransferPendingSectionState();
}

class _CentreTransferPendingSectionState
    extends ConsumerState<CentreTransferPendingSection> {
  List<CentreTransferRequest> _items = const <CentreTransferRequest>[];
  bool _loading = true;
  bool _mutating = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    if (!FeatureFlags.centreTransfer) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final res = await ref
        .read(centreTransferRepositoryProvider)
        .fetchPendingTransferRequests();
    if (!mounted) return;
    setState(() {
      if (res is CentreTransferSuccess<List<CentreTransferRequest>>) {
        _items = res.value;
      }
      _loading = false;
    });
  }

  Future<void> _decide(
    CentreTransferRequest req,
    DecisionAction action,
  ) async {
    final dto = await showAppDecisionSheet(
      context: context,
      action: action,
      title: '${action.label} Centre Transfer',
      subtitle:
          '${req.sourceCentreId} → ${req.destinationCentreId}. '
          '${action == DecisionAction.reject ? 'A reason is mandatory.' : 'Both counsellor and destination preacher approvals are required.'}',
    );
    if (dto == null || !mounted) return;
    setState(() => _mutating = true);
    final res = await ref
        .read(centreTransferRepositoryProvider)
        .decideTransferRequest(req.id, dto);
    if (!mounted) return;
    setState(() => _mutating = false);
    if (res is CentreTransferSuccess<CentreTransferRequest>) {
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == DecisionAction.approve
                ? 'Transfer approval recorded.'
                : 'Transfer rejected with reason.',
          ),
        ),
      );
    } else if (res is CentreTransferError<CentreTransferRequest>) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.failure.message)),
      );
    }
  }

  String _friendlyCentre(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toLowerCase().startsWith('c-')) {
      return trimmed.substring(2).toUpperCase();
    }
    return trimmed;
  }

  Future<void> _showReviewSheet(CentreTransferRequest req) async {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final routeLabel =
        '${_friendlyCentre(req.sourceCentreId)} → ${_friendlyCentre(req.destinationCentreId)}';
    final chosen = await showModalBottomSheet<DecisionAction>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                routeLabel,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                req.status.label,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (req.reason != null && req.reason!.isNotEmpty) ...[
                Text(
                  req.reason!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                'Submitted: ${AppDateTimeUtils.formatDateTimeIst(req.createdAt)}',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.error,
                        side: BorderSide(color: colorScheme.error),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Reject'),
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(DecisionAction.reject),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Approve'),
                      onPressed: () =>
                          Navigator.of(sheetCtx).pop(DecisionAction.approve),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    await _decide(req, chosen);
  }

  @override
  Widget build(BuildContext context) {
    if (!FeatureFlags.centreTransfer) return const SizedBox.shrink();
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            'Centre Transfers · ${_items.length}',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (_loading)
          const AppSkeletonList(
            itemCount: 1,
            itemHeight: 68,
            semanticLabel: 'Loading pending centre transfers',
          )
        else if (_items.isEmpty)
          const AppEmptyState(
            icon: Icons.transfer_within_a_station_outlined,
            title: 'No pending centre transfers',
            message: 'Centre transfer requests awaiting your decision appear here.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _items.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 68,
                color: colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final req = _items[index];
                final routeLabel =
                    '${_friendlyCentre(req.sourceCentreId)} → ${_friendlyCentre(req.destinationCentreId)}';
                return InkWell(
                  borderRadius: BorderRadius.vertical(
                    top: index == 0
                        ? const Radius.circular(AppRadius.card)
                        : Radius.zero,
                    bottom: index == _items.length - 1
                        ? const Radius.circular(AppRadius.card)
                        : Radius.zero,
                  ),
                  onTap: _mutating ? null : () => _showReviewSheet(req),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.transfer_within_a_station_outlined,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                routeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '${req.status.label} · 2-stage',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
