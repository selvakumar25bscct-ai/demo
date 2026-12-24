import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/widgets/app_loading_indicator.dart';

enum AppButtonVariant { primary, outlined, text, destructive }

/// Shared action button supporting common visual variants and loading state.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final content = isLoading
        ? AppLoadingIndicator(
            size: AppConstants.iconSizeSm,
            color:
                variant == AppButtonVariant.primary ||
                    variant == AppButtonVariant.destructive
                ? colorScheme.onPrimary
                : colorScheme.primary,
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: AppConstants.spacingSm),
                Icon(icon, size: AppConstants.iconSizeSm),
              ],
            ],
          );
    final enabledOnPressed = isLoading ? null : onPressed;
    final button = switch (variant) {
      AppButtonVariant.primary => FilledButton(
        onPressed: enabledOnPressed,
        child: content,
      ),
      AppButtonVariant.outlined => OutlinedButton(
        onPressed: enabledOnPressed,
        child: content,
      ),
      AppButtonVariant.text => TextButton(
        onPressed: enabledOnPressed,
        child: content,
      ),
      AppButtonVariant.destructive => FilledButton(
        onPressed: enabledOnPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.error,
          foregroundColor: colorScheme.onError,
        ),
        child: content,
      ),
    };

    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
