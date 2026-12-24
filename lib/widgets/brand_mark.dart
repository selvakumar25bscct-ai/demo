import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/utils/extensions.dart';

/// Reusable StraySpark identity mark (icon, title, and optional subtitle).
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.title = AppConstants.appName,
    this.subtitle,
  });

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    return Column(
      mainAxisAlignment: .center,
      children: [
        Container(
          width: AppConstants.brandIconSize + AppConstants.spacingLg,
          height: AppConstants.brandIconSize + AppConstants.spacingLg,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.pets_rounded,
            size: AppConstants.brandIconSize,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: AppConstants.spacingLg),
        Text(
          title,
          style: textTheme.headlineMedium?.copyWith(letterSpacing: -0.5),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppConstants.spacingSm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              subtitle!,
              textAlign: .center,
              style: textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class CompactBrandMark extends StatelessWidget {
  const CompactBrandMark({super.key, this.showName = true});

  final bool showName;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.pets_rounded,
            size: AppConstants.iconSizeSm,
            color: colorScheme.primary,
          ),
        ),
        if (showName) ...[
          const SizedBox(width: AppConstants.spacingSm),
          Text(
            AppConstants.appName,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}
