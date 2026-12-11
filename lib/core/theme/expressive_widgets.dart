import 'dart:async';
import 'dart:ui' show ImageFilter;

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
