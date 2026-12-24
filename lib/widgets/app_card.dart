import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';

/// Shared themed card with optional tap behavior and selected-state styling.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppConstants.spacingMd),
    this.color,
    this.borderSide,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final BorderSide? borderSide;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppConstants.radiusLg),
      side:
          borderSide ??
          BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    );
    final content = Padding(padding: padding, child: child);

    return Card(
      color: color,
      shape: shape,
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: BorderRadius.circular(AppConstants.radiusLg),
              onTap: onTap,
              child: content,
            ),
    );
  }
}
