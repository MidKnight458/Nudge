import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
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
