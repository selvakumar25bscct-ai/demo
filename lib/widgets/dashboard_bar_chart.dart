import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/widgets/app_card.dart';

/// Small responsive bar chart built with Flutter canvas; no chart package needed.
class DashboardBarChart extends StatelessWidget {
  const DashboardBarChart({
    super.key,
    required this.title,
    required this.values,
    required this.labels,
  }) : assert(values.length == labels.length && values.length > 0);

  final String title;
  final List<int> values;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final chartSummary = [
      for (var index = 0; index < labels.length; index++)
        '${labels[index]} ${values[index]}',
    ].join(', ');

    return Semantics(
      label: '$title: $chartSummary',
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppConstants.spacingMd),
            SizedBox(
              height: 128,
              width: double.infinity,
              child: CustomPaint(
                painter: _BarChartPainter(
                  values: values,
                  primaryColor: colorScheme.primary,
                  highlightColor: colorScheme.secondary,
                  gridColor: colorScheme.outlineVariant,
                ),
              ),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in labels)
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  const _BarChartPainter({
    required this.values,
    required this.primaryColor,
    required this.highlightColor,
    required this.gridColor,
  });

  final List<int> values;
  final Color primaryColor;
  final Color highlightColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const topInset = 8.0;
    const bottomInset = 6.0;
    final chartHeight = size.height - topInset - bottomInset;
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.65)
      ..strokeWidth = 1;

    for (var line = 0; line < 4; line++) {
      final y = topInset + chartHeight * line / 3;
      canvas.drawLine(
        Offset.zero.translate(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    final maximum = values.fold<int>(0, math.max);
    if (maximum == 0) return;

    final slotWidth = size.width / values.length;
    final barWidth = math.min(slotWidth * 0.52, 28.0);
    final barPaint = Paint()..isAntiAlias = true;

    for (var index = 0; index < values.length; index++) {
      final barHeight = chartHeight * values[index] / maximum;
      final left = index * slotWidth + (slotWidth - barWidth) / 2;
      final top = topInset + chartHeight - barHeight;
      barPaint.color = index == values.length - 1
          ? highlightColor
          : primaryColor;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, top, barWidth, barHeight),
          topLeft: const Radius.circular(AppConstants.radiusSm),
          topRight: const Radius.circular(AppConstants.radiusSm),
        ),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) =>
      !listEquals(values, oldDelegate.values) ||
      primaryColor != oldDelegate.primaryColor ||
      highlightColor != oldDelegate.highlightColor ||
      gridColor != oldDelegate.gridColor;
}
