import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/widgets.dart';

/// Legacy route retained to avoid modifying unrelated router declarations.
/// `/seva/requests*` was replaced by direct booking and peer replacement in
/// `openapi.yaml` v0.4.0.
class SevaRequestDetailScreen extends StatelessWidget {
  const SevaRequestDetailScreen({
    super.key,
    required this.requestId,
  });

  final String requestId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Seva Request')),
      body: const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: ResponsiveConstrainedBox(
            maxWidth: AppBreakpoints.readableFormMaxWidth,
            child: AppEmptyState(
              icon: Icons.info_outline,
              title: 'Replaced in Seva v2',
              message:
                  'Seva requests were replaced by direct booking and peer '
                  'replacement in API contract v0.4.0.',
            ),
          ),
        ),
      ),
    );
  }
}
