import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';
import 'package:nudge/core/utils/date_formatters.dart';
import 'package:nudge/features/appointments/domain/day_timeline.dart';
import 'package:nudge/features/settings/domain/app_preferences.dart';

/// Compact dashed-outline empty card highlighting an available time window
/// inside a booked day's schedule, allowing one-tap appointment creation.
class AvailableSlotCard extends StatelessWidget {
  const AvailableSlotCard({
    super.key,
    required this.day,
    required this.range,
    required this.onTap,
    this.worker,
  });

  final DateTime day;
  final AvailableTimeRange range;
  final VoidCallback onTap;
  final WorkerProfile? worker;

  String _formatRangeLabel() {
    final startDt = range.startDateTime(day);
    final endDt = range.endDateTime(day);
    if (range.endMinutes >= 24 * 60) {
      return '${DateFormatters.formatTime(startDt)} - 24:00';
    }
    return DateFormatters.formatTimeRange(startDt, endDt);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accentColor = worker != null
        ? Color(worker!.colorValue)
        : colorScheme.primary;

    return Semantics(
      button: true,
      label: '${_formatRangeLabel()}, ${l10n.availableTimeLabel}',
      child: CustomPaint(
        painter: _DashedRRectPainter(
          color: accentColor.withValues(alpha: 0.42),
          radius: PixelShapes.cardRadius,
        ),
        child: Material(
          color: accentColor.withValues(alpha: 0.05),
          borderRadius: PixelShapes.cardBorderRadius,
          child: InkWell(
            borderRadius: PixelShapes.cardBorderRadius,
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.38),
                      borderRadius: PixelShapes.pillBorderRadius,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surface.withValues(
                                  alpha: 0.85,
                                ),
                                borderRadius: PixelShapes.pillBorderRadius,
                                border: Border.all(
                                  color: accentColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                _formatRangeLabel(),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: accentColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              l10n.availableTimeLabel,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.availableSlotsHint(
                            range.slotCount,
                            range.durationMinutes,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: accentColor.withValues(alpha: 0.14),
                    foregroundColor: accentColor,
                    child: const Icon(Icons.add_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.35
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).deflate(0.75);
    final path = Path()..addRRect(rrect);

    const dashLength = 6.0;
    const gapLength = 4.5;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}
