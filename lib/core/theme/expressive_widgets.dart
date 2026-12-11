import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, PointMode, lerpDouble;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_motion.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';

/// Wraps [child] with a subtle Material 3 Expressive spring scale pulse when
/// [pulseKey] changes, falling back to an immediate static render under OS
/// reduced-motion settings.
class ExpressiveSpringScale extends StatefulWidget {
  const ExpressiveSpringScale({
    super.key,
    required this.child,
    required this.pulseKey,
    this.startScale = 0.92,
    this.spring = ExpressiveMotion.spatialFast,
  });

  final Widget child;
  final Object? pulseKey;
  final double startScale;
  final SpringDescription spring;

  @override
  State<ExpressiveSpringScale> createState() => _ExpressiveSpringScaleState();
}

class _ExpressiveSpringScaleState extends State<ExpressiveSpringScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void didUpdateWidget(ExpressiveSpringScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulseKey == oldWidget.pulseKey) {
      return;
    }
    if (ExpressiveMotion.isReduced(context)) {
      _controller.value = 1.0;
      return;
    }
    unawaited(
      _controller.animateWith(
        SpringSimulation(
          widget.spring,
          widget.startScale,
          1.0,
          0.0,
          tolerance: const Tolerance(distance: 0.002, velocity: 0.01),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        return Transform.scale(scale: _controller.value, child: child);
      },
    );
  }
}

/// Tinted squircle icon container aligned with Android 16 Pixel Expressive
/// lists and summary banners.
class ExpressiveIconBadge extends StatelessWidget {
  const ExpressiveIconBadge({
    super.key,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    this.size = 42,
    this.iconSize = 20,
    this.borderRadius,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final double size;
  final double iconSize;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius ?? PixelShapes.squircleIconBorderRadius,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: foregroundColor),
    );
  }
}

/// Renders [children] as a borderless Android 16 Pixel Expressive segmented
/// group (`24dp` outer corners, `6dp` inner corners, `3dp` canvas gaps).
class ExpressiveGroupedSection extends StatelessWidget {
  const ExpressiveGroupedSection({
    super.key,
    required this.children,
    this.gap = PixelShapes.groupedGap,
    this.itemColor,
  });

  final List<Widget> children;
  final double gap;
  final Color? itemColor;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedItemColor =
        itemColor ?? AppTheme.cardSurfaceColor(colorScheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          Material(
            color: resolvedItemColor,
            borderRadius: PixelShapes.segmentedItemRadius(i, children.length),
            clipBehavior: Clip.antiAlias,
            child: children[i],
          ),
        ],
      ],
    );
  }
}

/// Destination metadata rendered inside [ExpressiveFloatingNavBar].
@immutable
class ExpressiveFloatingNavItem {
  const ExpressiveFloatingNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Google Photos / Instagram-inspired floating frosted navigation pill that
/// hovers over scrollable content while preserving Material 3 roles, spring
/// feedback, and screen-reader semantics.
class ExpressiveFloatingNavBar extends StatelessWidget {
  const ExpressiveFloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.items,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<ExpressiveFloatingNavItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: PixelShapes.pillBorderRadius,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: isDark ? 0.38 : 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: isDark ? 0.22 : 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: PixelShapes.pillBorderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isDark
                  ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.84)
                  : colorScheme.surfaceContainerLowest.withValues(alpha: 0.86),
              borderRadius: PixelShapes.pillBorderRadius,
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(
                  alpha: isDark ? 0.34 : 0.45,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _FloatingNavSlot(
                        item: items[i],
                        isSelected: i == selectedIndex,
                        onTap: () => onDestinationSelected(i),
                      ),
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

class _FloatingNavSlot extends StatelessWidget {
  const _FloatingNavSlot({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final ExpressiveFloatingNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ExpressiveSpringScale(
      pulseKey: isSelected,
      startScale: 0.92,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: item.label,
        child: Tooltip(
          message: item.label,
          excludeFromSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: PixelShapes.pillBorderRadius,
              onTap: onTap,
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: AnimatedContainer(
                    duration: ExpressiveMotion.duration(
                      context,
                      ExpressiveMotion.fastDuration,
                    ),
                    curve: ExpressiveMotion.curve(
                      context,
                      ExpressiveMotion.spatialCurve,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colorScheme.primaryContainer
                          : Colors.transparent,
                      borderRadius: PixelShapes.pillBorderRadius,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isSelected ? item.selectedIcon : item.icon,
                          size: 22,
                          color: isSelected
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isSelected
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Material 3 Expressive shape-morphing loading indicator backed by
/// [MaterialShapes], [MaterialShapeBorder], and [Springs.expressiveFastSpatial].
///
/// Use the default constructor (`contained: true`, `size: 48`) for screen or
/// empty-state loading, and [ExpressiveLoadingIndicator.compact] for inline
/// buttons, app bars, and banners where it inherits ambient icon/button color.
class ExpressiveLoadingIndicator extends StatefulWidget {
  const ExpressiveLoadingIndicator({
    super.key,
    this.size = 48.0,
    this.contained = true,
    this.color,
    this.containerColor,
    this.semanticsLabel,
  });

  const ExpressiveLoadingIndicator.compact({
    super.key,
    this.size = 18.0,
    this.color,
    this.semanticsLabel,
  }) : contained = false,
       containerColor = null;

  /// Official 7-shape Material 3 Expressive loading sequence.
  static final List<RoundedPolygon> defaultPolygons = <RoundedPolygon>[
    MaterialShapes.softBurst,
    MaterialShapes.cookie9Sided,
    MaterialShapes.pentagon,
    MaterialShapes.pill,
    MaterialShapes.sunny,
    MaterialShapes.cookie4Sided,
    MaterialShapes.oval,
  ];

  static final List<ShapeBorderTween> _tweens = <ShapeBorderTween>[
    for (var i = 0; i < defaultPolygons.length; i++)
      ShapeBorderTween(
        begin: MaterialShapeBorder(shape: defaultPolygons[i]),
        end: MaterialShapeBorder(
          shape: defaultPolygons[(i + 1) % defaultPolygons.length],
        ),
      ),
  ];

  static final SpringSimulation _stepSpring = SpringSimulation(
    Springs.expressiveFastSpatial,
    0.0,
    1.0,
    0.0,
  );
  static final double _stepSpringStart = _stepSpring.x(0.0);
  static final double _stepSpringEnd = _stepSpring.x(0.65);

  final double size;
  final bool contained;
  final Color? color;
  final Color? containerColor;
  final String? semanticsLabel;

  @override
  State<ExpressiveLoadingIndicator> createState() =>
      _ExpressiveLoadingIndicatorState();
}

class _ExpressiveLoadingIndicatorState extends State<ExpressiveLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4550),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ExpressiveMotion.isReduced(context)) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _evaluateStepSpring(double localT) {
    final span =
        (ExpressiveLoadingIndicator._stepSpringEnd -
                ExpressiveLoadingIndicator._stepSpringStart)
            .abs();
    final divisor = span < 1e-6
        ? 1.0
        : (ExpressiveLoadingIndicator._stepSpringEnd -
              ExpressiveLoadingIndicator._stepSpringStart);
    final raw =
        (ExpressiveLoadingIndicator._stepSpring.x(localT * 0.65) -
            ExpressiveLoadingIndicator._stepSpringStart) /
        divisor;
    return raw.clamp(0.0, 1.06);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reducedMotion = ExpressiveMotion.isReduced(context);
    final resolvedContainerColor =
        widget.containerColor ?? colorScheme.primaryContainer;
    final resolvedShapeColor = widget.contained
        ? (widget.color ?? colorScheme.onPrimaryContainer)
        : (widget.color ?? IconTheme.of(context).color ?? colorScheme.primary);
    final indicatorSize = widget.contained ? widget.size * 0.66 : widget.size;
    final label =
        widget.semanticsLabel ??
        AppLocalizations.of(context).loadingSemanticsLabel;

    final morphingShape = reducedMotion
        ? SizedBox.square(
            dimension: indicatorSize,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: resolvedShapeColor,
                shape: MaterialShapeBorder(
                  shape: ExpressiveLoadingIndicator.defaultPolygons.first,
                ),
              ),
            ),
          )
        : AnimatedBuilder(
            animation: _controller,
            builder: (BuildContext context, _) {
              final count = ExpressiveLoadingIndicator._tweens.length;
              final scaled = _controller.value * count;
              final stepIndex = scaled.floor() % count;
              final localT = scaled - scaled.floor();
              final springT = _evaluateStepSpring(localT);
              final angle = (stepIndex + springT) * (4 * math.pi / count);
              final shape =
                  ExpressiveLoadingIndicator._tweens[stepIndex].lerp(springT) ??
                  MaterialShapeBorder(
                    shape: ExpressiveLoadingIndicator.defaultPolygons.first,
                  );

              return SizedBox.square(
                dimension: indicatorSize,
                child: Transform.rotate(
                  angle: angle,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: resolvedShapeColor,
                      shape: shape,
                    ),
                  ),
                ),
              );
            },
          );

    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: widget.contained
            ? Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: resolvedContainerColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: morphingShape,
              )
            : SizedBox.square(
                dimension: widget.size,
                child: Center(child: morphingShape),
              ),
      ),
    );
  }
}

/// Material 3 Expressive wavy linear progress bar supporting determinate,
/// animated-determinate, and indeterminate states with rounded track gap and
/// stop-indicator dot.
class ExpressiveWavyProgressIndicator extends StatefulWidget {
  const ExpressiveWavyProgressIndicator({
    super.key,
    this.value,
    this.color,
    this.trackColor,
    this.height = 12.0,
    this.strokeWidth = 4.0,
    this.wavelength = 24.0,
    this.amplitude = 3.0,
    this.trackGap = 6.0,
    this.animateWave,
    this.semanticsLabel,
    this.semanticsValue,
  });

  final double? value;
  final Color? color;
  final Color? trackColor;
  final double height;
  final double strokeWidth;
  final double wavelength;
  final double amplitude;
  final double trackGap;
  final bool? animateWave;
  final String? semanticsLabel;
  final String? semanticsValue;

  @override
  State<ExpressiveWavyProgressIndicator> createState() =>
      _ExpressiveWavyProgressIndicatorState();
}

class _ExpressiveWavyProgressIndicatorState
    extends State<ExpressiveWavyProgressIndicator>
    with TickerProviderStateMixin {
  late final AnimationController _waveController;
  late final AnimationController _valueController;
  late double _fromValue;
  late double _targetValue;
  double _discretePhaseOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _fromValue = (widget.value ?? 0.0).clamp(0.0, 1.0);
    _targetValue = _fromValue;
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _valueController = AnimationController(
      vsync: this,
      duration: ExpressiveMotion.emphasizeDuration,
      value: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncWaveAnimation(context);
  }

  @override
  void didUpdateWidget(ExpressiveWavyProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      if (widget.value != null) {
        final nextTarget = widget.value!.clamp(0.0, 1.0);
        final current =
            lerpDouble(
              _fromValue,
              _targetValue,
              ExpressiveMotion.spatialCurve.transform(_valueController.value),
            ) ??
            _targetValue;
        _fromValue = current;
        _targetValue = nextTarget;
        if (ExpressiveMotion.isReduced(context)) {
          _valueController.value = 1.0;
        } else {
          _discretePhaseOffset += math.pi;
          unawaited(_valueController.forward(from: 0.0));
        }
      } else {
        _valueController.value = 1.0;
      }
    }
    _syncWaveAnimation(context);
  }

  void _syncWaveAnimation(BuildContext context) {
    final reduced = ExpressiveMotion.isReduced(context);
    final v = widget.value;
    final shouldLoop =
        !reduced &&
        (widget.animateWave ?? (v == null)) &&
        (v == null || (v > 0.0 && v < 1.0));
    if (shouldLoop) {
      if (!_waveController.isAnimating) {
        unawaited(_waveController.repeat());
      }
    } else if (_waveController.isAnimating) {
      _waveController.stop();
    }
  }

  @override
  void dispose() {
    _waveController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reducedMotion = ExpressiveMotion.isReduced(context);
    final textDirection = Directionality.of(context);
    final activeColor = widget.color ?? colorScheme.primary;
    final resolvedTrackColor =
        widget.trackColor ?? colorScheme.secondaryContainer;
    final v = widget.value?.clamp(0.0, 1.0);
    final semanticsValue =
        widget.semanticsValue ?? (v != null ? '${(v * 100).round()}%' : null);

    return Semantics(
      label: widget.semanticsLabel,
      value: semanticsValue,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[
            _waveController,
            _valueController,
          ]),
          builder: (BuildContext context, _) {
            final eased = ExpressiveMotion.spatialCurve.transform(
              _valueController.value,
            );
            final displayProgress = widget.value == null
                ? null
                : (lerpDouble(_fromValue, _targetValue, eased) ?? _targetValue)
                      .clamp(0.0, 1.0);
            final phase = _waveController.isAnimating
                ? _waveController.value * 2 * math.pi
                : _discretePhaseOffset -
                      (1.0 - _valueController.value) * math.pi;

            return CustomPaint(
              painter: _ExpressiveWavyProgressPainter(
                progress: displayProgress,
                phase: phase,
                cycle: _waveController.value,
                activeColor: activeColor,
                trackColor: resolvedTrackColor,
                strokeWidth: widget.strokeWidth,
                wavelength: widget.wavelength,
                amplitude: widget.amplitude,
                trackGap: widget.trackGap,
                reducedMotion: reducedMotion,
                isRtl: textDirection == TextDirection.rtl,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ExpressiveWavyProgressPainter extends CustomPainter {
  const _ExpressiveWavyProgressPainter({
    required this.progress,
    required this.phase,
    required this.cycle,
    required this.activeColor,
    required this.trackColor,
    required this.strokeWidth,
    required this.wavelength,
    required this.amplitude,
    required this.trackGap,
    required this.reducedMotion,
    required this.isRtl,
  });

  final double? progress;
  final double phase;
  final double cycle;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;
  final double wavelength;
  final double amplitude;
  final double trackGap;
  final bool reducedMotion;
  final bool isRtl;

  @override
  void paint(Canvas canvas, Size size) {
    final capInset = strokeWidth / 2;
    final left = capInset;
    final right = size.width - capInset;
    final usableWidth = right - left;
    if (usableWidth <= 0) {
      return;
    }

    if (isRtl) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    final centerY = size.height / 2;
    final maxAmp = reducedMotion
        ? 0.0
        : math.min(amplitude, math.max(0.0, (size.height - strokeWidth) / 2));

    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;

    final p = progress;
    if (p != null) {
      final activeEnd = left + usableWidth * p;
      final double ampFactor;
      if (p < 0.08) {
        ampFactor = (p / 0.08).clamp(0.0, 1.0);
      } else if (p > 0.92) {
        ampFactor = ((1.0 - p) / 0.08).clamp(0.0, 1.0);
      } else {
        ampFactor = 1.0;
      }
      final amp = maxAmp * ampFactor;

      final trackStart = p <= 0.0
          ? left
          : math.min(right, activeEnd + trackGap);
      if (trackStart < right) {
        canvas.drawLine(
          Offset(trackStart, centerY),
          Offset(right, centerY),
          trackPaint,
        );
      }
      if (p < 0.99 && right - trackStart >= strokeWidth) {
        canvas.drawCircle(Offset(right, centerY), strokeWidth * 0.42, dotPaint);
      }
      if (p > 0.0) {
        _drawWavySegment(
          canvas: canvas,
          paint: activePaint,
          startX: left,
          endX: activeEnd,
          waveOriginX: left,
          centerY: centerY,
          amplitude: amp,
        );
      }
    } else {
      canvas.drawLine(
        Offset(left, centerY),
        Offset(right, centerY),
        trackPaint,
      );
      final double startFrac;
      final double endFrac;
      if (reducedMotion) {
        startFrac = 0.25;
        endFrac = 0.75;
      } else {
        final headT = Curves.easeOutCubic.transform(cycle);
        final tailT = Curves.easeInCubic.transform(cycle);
        startFrac = ((tailT * 1.35) - 0.15).clamp(0.0, 1.0);
        endFrac = (headT * 1.15).clamp(0.0, 1.0);
      }
      if (endFrac > startFrac) {
        _drawWavySegment(
          canvas: canvas,
          paint: activePaint,
          startX: left + usableWidth * startFrac,
          endX: left + usableWidth * endFrac,
          waveOriginX: left,
          centerY: centerY,
          amplitude: maxAmp,
        );
      }
    }

    if (isRtl) {
      canvas.restore();
    }
  }

  void _drawWavySegment({
    required Canvas canvas,
    required Paint paint,
    required double startX,
    required double endX,
    required double waveOriginX,
    required double centerY,
    required double amplitude,
  }) {
    final span = endX - startX;
    if (span <= 0) {
      canvas.drawPoints(PointMode.points, <Offset>[
        Offset(startX, centerY),
      ], paint);
      return;
    }
    if (amplitude <= 0.05) {
      canvas.drawLine(Offset(startX, centerY), Offset(endX, centerY), paint);
      return;
    }

    final safeWave = wavelength <= 1.0 ? 24.0 : wavelength;
    final path = Path();
    double sampleY(double x) {
      final dx = x - waveOriginX;
      return centerY +
          amplitude * math.sin((dx / safeWave) * 2 * math.pi - phase);
    }

    path.moveTo(startX, sampleY(startX));
    const step = 1.5;
    for (var x = startX + step; x < endX; x += step) {
      path.lineTo(x, sampleY(x));
    }
    path.lineTo(endX, sampleY(endX));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ExpressiveWavyProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.phase != phase ||
        oldDelegate.cycle != cycle ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.wavelength != wavelength ||
        oldDelegate.amplitude != amplitude ||
        oldDelegate.trackGap != trackGap ||
        oldDelegate.reducedMotion != reducedMotion ||
        oldDelegate.isRtl != isRtl;
  }
}
