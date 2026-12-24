import 'package:material_ui/material_ui.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_empty_state.dart';

/// Error presentation with an optional retry action.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      title: title,
      description: message,
      icon: Icons.error_outline_rounded,
      action: onRetry == null
          ? null
          : AppButton(
              label: retryLabel,
              icon: Icons.refresh_rounded,
              variant: AppButtonVariant.outlined,
              onPressed: onRetry,
            ),
    );
  }
}
