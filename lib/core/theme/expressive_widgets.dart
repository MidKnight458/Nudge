import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, PointMode, lerpDouble;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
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

/// Visual intensity preset for Material 3 Haze-style frosted glass surfaces.
enum ExpressiveGlassPreset {
  /// Floating chrome such as bottom navigation bars and action docks.
  chrome,

  /// Compact floating pills and pull-to-refresh badges.
  badge,

  /// Modal sheets and dialogs layered over live app content.
  overlay,

  /// High-blur, high-opacity privacy veil that keeps sensitive data illegible.
  privacy,
}

/// Reusable Material 3 frosted-glass surface backed by `BackdropFilter`
/// (`ImageFilter.blur`), calibrated for Light, Dark, and AMOLED pitch-black
/// themes, with an automatic opaque fallback under OS high-contrast settings.
///
/// Apply only to floating chrome, badges, sheets, dialogs, and privacy veils—
/// never inside repeating scrolling list items.
class ExpressiveGlassSurface extends StatelessWidget {
  const ExpressiveGlassSurface({
    super.key,
    required this.child,
    this.preset = ExpressiveGlassPreset.chrome,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.border,
    this.boxShadow,
    this.padding,
    this.showTopHighlight,
    this.blurSigmaOverride,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final ExpressiveGlassPreset preset;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final EdgeInsetsGeometry? padding;
  final bool? showTopHighlight;
  final double? blurSigmaOverride;
  final Clip clipBehavior;

  static bool isAmoledScheme(ColorScheme colorScheme) =>
      colorScheme.brightness == Brightness.dark &&
      colorScheme.surface.toARGB32() == 0xFF000000;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isAmoled = isAmoledScheme(colorScheme);
    final highContrast = MediaQuery.maybeHighContrastOf(context) ?? false;

    final resolvedRadius = shape == BoxShape.circle ? null : borderRadius;
    final config = _resolvePreset(
      preset: preset,
      colorScheme: colorScheme,
      isDark: isDark,
      isAmoled: isAmoled,
    );
    final sigma = blurSigmaOverride ?? config.sigma;
    final effectiveTopHighlight = showTopHighlight ?? config.showTopHighlight;
    final effectiveBorder = border ?? config.defaultBorder;

    final Widget paddedChild = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    if (highContrast || sigma <= 0) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: preset == ExpressiveGlassPreset.privacy
              ? AppTheme.canvasColor(colorScheme)
              : (isDark
                    ? colorScheme.surfaceContainerHigh
                    : colorScheme.surfaceContainerLowest),
          shape: shape,
          borderRadius: resolvedRadius,
          border:
              border ??
              (preset == ExpressiveGlassPreset.privacy
                  ? null
                  : Border.all(color: colorScheme.outline)),
          boxShadow: boxShadow,
        ),
        child: _clip(
          shape: shape,
          borderRadius: resolvedRadius,
          clipBehavior: clipBehavior,
          child: paddedChild,
        ),
      );
    }

    final BoxDecoration glassDecoration = BoxDecoration(
      color: config.tintColor,
      gradient: effectiveTopHighlight
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const <double>[0.0, 0.45, 1.0],
              colors: <Color>[
                Colors.white.withValues(alpha: config.topSheenAlpha),
                Colors.white.withValues(alpha: config.topSheenAlpha * 0.18),
                Colors.transparent,
              ],
            )
          : null,
      shape: shape,
      borderRadius: resolvedRadius,
      border: effectiveBorder,
    );

    final Widget filtered = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: DecoratedBox(decoration: glassDecoration, child: paddedChild),
    );

    final Widget clipped = _clip(
      shape: shape,
      borderRadius: resolvedRadius,
      clipBehavior: clipBehavior,
      child: filtered,
    );

    if (boxShadow == null || boxShadow!.isEmpty) {
      return clipped;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: resolvedRadius,
        boxShadow: boxShadow,
      ),
      child: clipped,
    );
  }

  Widget _clip({
    required BoxShape shape,
    required BorderRadius? borderRadius,
    required Clip clipBehavior,
    required Widget child,
  }) {
    if (shape == BoxShape.circle) {
      return ClipOval(clipBehavior: clipBehavior, child: child);
    }
    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: clipBehavior,
        child: child,
      );
    }
    return ClipRect(clipBehavior: clipBehavior, child: child);
  }

  _GlassPresetSpec _resolvePreset({
    required ExpressiveGlassPreset preset,
    required ColorScheme colorScheme,
    required bool isDark,
    required bool isAmoled,
  }) {
    final rimColor = isAmoled
        ? Colors.white.withValues(alpha: 0.14)
        : (isDark
              ? Colors.white.withValues(alpha: 0.12)
              : colorScheme.outlineVariant.withValues(alpha: 0.48));

    switch (preset) {
      case ExpressiveGlassPreset.chrome:
        return _GlassPresetSpec(
          sigma: 18,
          tintColor: isAmoled
              ? const Color(0xFF14141B).withValues(alpha: 0.80)
              : (isDark
                    ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.78)
                    : colorScheme.surfaceContainerLowest.withValues(
                        alpha: 0.78,
                      )),
          topSheenAlpha: isDark ? 0.08 : 0.36,
          showTopHighlight: true,
          defaultBorder: Border.all(color: rimColor),
        );
      case ExpressiveGlassPreset.badge:
        return _GlassPresetSpec(
          sigma: 16,
          tintColor: isAmoled
              ? const Color(0xFF16161E).withValues(alpha: 0.82)
              : (isDark
                    ? colorScheme.surfaceContainerHigh.withValues(alpha: 0.78)
                    : colorScheme.surfaceContainerLowest.withValues(
                        alpha: 0.80,
                      )),
          topSheenAlpha: isDark ? 0.10 : 0.40,
          showTopHighlight: true,
          defaultBorder: Border.all(color: rimColor),
        );
      case ExpressiveGlassPreset.overlay:
        return _GlassPresetSpec(
          sigma: 22,
          tintColor: isAmoled
              ? const Color(0xFF0F0F15).withValues(alpha: 0.86)
              : (isDark
                    ? colorScheme.surfaceContainerLow.withValues(alpha: 0.84)
                    : colorScheme.surfaceContainerLowest.withValues(
                        alpha: 0.86,
                      )),
          topSheenAlpha: isDark ? 0.06 : 0.32,
          showTopHighlight: true,
          defaultBorder: Border.all(color: rimColor),
        );
      case ExpressiveGlassPreset.privacy:
        return _GlassPresetSpec(
          sigma: 30,
          tintColor: isAmoled
              ? const Color(0xFF030305).withValues(alpha: 0.88)
              : (isDark
                    ? colorScheme.surface.withValues(alpha: 0.86)
                    : colorScheme.surfaceContainerLowest.withValues(
                        alpha: 0.88,
                      )),
          topSheenAlpha: 0.0,
          showTopHighlight: false,
          defaultBorder: null,
        );
    }
  }
}

class _GlassPresetSpec {
  const _GlassPresetSpec({
    required this.sigma,
    required this.tintColor,
    required this.topSheenAlpha,
    required this.showTopHighlight,
    required this.defaultBorder,
  });

  final double sigma;
  final Color tintColor;
  final double topSheenAlpha;
  final bool showTopHighlight;
  final BoxBorder? defaultBorder;
}

/// Frosted Material 3 bottom-sheet chrome with rounded `28dp` top corners,
/// specular hairline rim, and optional drag handle pill.
///
/// Set [expand] to `true` when used directly inside a
/// [DraggableScrollableSheet]'s builder so the sheet stretches cleanly while
/// resizing.
class ExpressiveGlassSheetContainer extends StatelessWidget {
  const ExpressiveGlassSheetContainer({
    super.key,
    required this.child,
    this.showDragHandle = true,
    this.expand = false,
  });

  final Widget child;
  final bool showDragHandle;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isAmoled = ExpressiveGlassSurface.isAmoledScheme(colorScheme);

    return ExpressiveGlassSurface(
      preset: ExpressiveGlassPreset.overlay,
      borderRadius: PixelShapes.bottomSheetBorderRadius,
      border: Border.all(
        color: isAmoled
            ? Colors.white.withValues(alpha: 0.14)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : colorScheme.outlineVariant.withValues(alpha: 0.45)),
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: colorScheme.shadow.withValues(alpha: isDark ? 0.42 : 0.14),
          blurRadius: 28,
          offset: const Offset(0, -6),
        ),
      ],
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showDragHandle)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.40,
                      ),
                      borderRadius: PixelShapes.pillBorderRadius,
                    ),
                  ),
                ),
              ),
            if (expand)
              Expanded(child: child)
            else
              Flexible(fit: FlexFit.loose, child: child),
          ],
        ),
      ),
    );
  }
}

/// Frosted Material 3 dialog container wrapping custom `Dialog` content or a
/// transparent `AlertDialog`.
class ExpressiveGlassDialogFrame extends StatelessWidget {
  const ExpressiveGlassDialogFrame({
    super.key,
    required this.child,
    this.borderRadius = PixelShapes.dialogBorderRadius,
  });

  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return ExpressiveGlassSurface(
      preset: ExpressiveGlassPreset.overlay,
      borderRadius: borderRadius,
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: colorScheme.shadow.withValues(alpha: isDark ? 0.46 : 0.18),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: colorScheme.shadow.withValues(alpha: isDark ? 0.24 : 0.08),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Opens a modal bottom sheet styled with [ExpressiveGlassSurface] and a
/// lighter translucent barrier scrim so blurred app content remains subtly
/// visible underneath.
///
/// Set [wrapInContainer] to `false` when [builder] returns a
/// [DraggableScrollableSheet], and place [ExpressiveGlassSheetContainer]
/// with `expand: true` inside its builder instead.
Future<T?> showExpressiveGlassBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = true,
  bool showDragHandle = true,
  bool wrapInContainer = true,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = false,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useRootNavigator: useRootNavigator,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.46 : 0.28),
    builder: (BuildContext sheetContext) {
      final content = builder(sheetContext);
      if (!wrapInContainer) {
        return content;
      }
      return ExpressiveGlassSheetContainer(
        showDragHandle: showDragHandle,
        child: content,
      );
    },
  );
}

/// Opens a dialog with a calibrated translucent barrier scrim suited for
/// [ExpressiveGlassDialogFrame] surfaces.
Future<T?> showExpressiveGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.26),
    builder: builder,
  );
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

    return ExpressiveGlassSurface(
      preset: ExpressiveGlassPreset.chrome,
      borderRadius: PixelShapes.pillBorderRadius,
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: colorScheme.shadow.withValues(alpha: isDark ? 0.40 : 0.16),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: colorScheme.shadow.withValues(alpha: isDark ? 0.22 : 0.08),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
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

/// Material 3 Expressive wavy circular progress indicator drawing a sinusoidal
/// wave arc around a circular track with rounded caps and active-to-track gap.
///
/// Supports indeterminate loading (`value == null`), determinate progress,
/// and `.compact` sizing for inline buttons, app bars, and banners (inheriting
/// ambient [IconTheme] or [ColorScheme.primary] colors).
class ExpressiveWavyCircularIndicator extends StatefulWidget {
  const ExpressiveWavyCircularIndicator({
    super.key,
    this.value,
    this.size = 44.0,
    this.strokeWidth = 4.0,
    this.amplitude = 2.2,
    this.waveCount = 8,
    this.trackGap = 4.5,
    this.rotationOffset = 0.0,
    this.color,
    this.trackColor,
    this.showTrack = true,
    this.animateWave,
    this.semanticsLabel,
    this.semanticsValue,
  });

  const ExpressiveWavyCircularIndicator.compact({
    super.key,
    this.value,
    this.size = 18.0,
    this.strokeWidth = 2.4,
    this.amplitude = 1.15,
    this.waveCount = 6,
    this.trackGap = 2.5,
    this.rotationOffset = 0.0,
    this.color,
    this.trackColor,
    this.showTrack = true,
    this.animateWave,
    this.semanticsLabel,
    this.semanticsValue,
  });

  final double? value;
  final double size;
  final double strokeWidth;
  final double amplitude;
  final int waveCount;
  final double trackGap;
  final double rotationOffset;
  final Color? color;
  final Color? trackColor;
  final bool showTrack;
  final bool? animateWave;
  final String? semanticsLabel;
  final String? semanticsValue;

  @override
  State<ExpressiveWavyCircularIndicator> createState() =>
      _ExpressiveWavyCircularIndicatorState();
}

class _ExpressiveWavyCircularIndicatorState
    extends State<ExpressiveWavyCircularIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation(context);
  }

  @override
  void didUpdateWidget(ExpressiveWavyCircularIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation(context);
  }

  void _syncAnimation(BuildContext context) {
    final reduced = ExpressiveMotion.isReduced(context);
    final v = widget.value;
    final shouldLoop =
        !reduced &&
        (widget.animateWave ?? (v == null)) &&
        (v == null || (v > 0.0 && v < 1.0));
    if (shouldLoop) {
      if (!_controller.isAnimating) {
        unawaited(_controller.repeat());
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reducedMotion = ExpressiveMotion.isReduced(context);
    final activeColor =
        widget.color ?? IconTheme.of(context).color ?? colorScheme.primary;
    final resolvedTrackColor =
        widget.trackColor ??
        (widget.size <= 24
            ? activeColor.withValues(alpha: 0.22)
            : colorScheme.secondaryContainer);
    final v = widget.value?.clamp(0.0, 1.0);
    final semanticsLabel =
        widget.semanticsLabel ??
        AppLocalizations.of(context).loadingSemanticsLabel;
    final semanticsValue =
        widget.semanticsValue ?? (v != null ? '${(v * 100).round()}%' : null);

    return Semantics(
      label: semanticsLabel,
      value: semanticsValue,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, _) {
            return CustomPaint(
              painter: _ExpressiveWavyCircularPainter(
                value: v,
                cycle: _controller.value,
                activeColor: activeColor,
                trackColor: resolvedTrackColor,
                strokeWidth: widget.strokeWidth,
                amplitude: widget.amplitude,
                waveCount: widget.waveCount,
                trackGap: widget.trackGap,
                rotationOffset: widget.rotationOffset,
                showTrack: widget.showTrack,
                reducedMotion: reducedMotion,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ExpressiveWavyCircularPainter extends CustomPainter {
  const _ExpressiveWavyCircularPainter({
    required this.value,
    required this.cycle,
    required this.activeColor,
    required this.trackColor,
    required this.strokeWidth,
    required this.amplitude,
    required this.waveCount,
    required this.trackGap,
    required this.rotationOffset,
    required this.showTrack,
    required this.reducedMotion,
  });

  final double? value;
  final double cycle;
  final Color activeColor;
  final Color trackColor;
  final double strokeWidth;
  final double amplitude;
  final int waveCount;
  final double trackGap;
  final double rotationOffset;
  final bool showTrack;
  final bool reducedMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final maxOuterRadius =
        (math.min(size.width, size.height) - strokeWidth) / 2;
    if (maxOuterRadius <= 0) {
      return;
    }

    final safeAmp = reducedMotion
        ? 0.0
        : math.min(amplitude, maxOuterRadius * 0.22);
    final baseRadius = maxOuterRadius - safeAmp;
    final center = Offset(size.width / 2, size.height / 2);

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

    final double activeStart;
    final double activeSweep;
    final double phase;
    final double effectiveAmp;

    final v = value;
    if (v != null) {
      final p = v.clamp(0.0, 1.0);
      activeStart = -math.pi / 2 + rotationOffset;
      activeSweep = p * 2 * math.pi;
      phase = cycle * 4 * math.pi;
      final double ampFactor;
      if (p < 0.12) {
        ampFactor = (p / 0.12).clamp(0.0, 1.0);
      } else if (p > 0.92) {
        ampFactor = ((1.0 - p) / 0.08).clamp(0.0, 1.0);
      } else {
        ampFactor = 1.0;
      }
      effectiveAmp = safeAmp * ampFactor;
    } else if (reducedMotion) {
      activeStart = -math.pi / 2 + rotationOffset;
      activeSweep = math.pi * 1.45;
      phase = 0.0;
      effectiveAmp = 0.0;
    } else {
      final head = const Interval(
        0.0,
        0.75,
        curve: Curves.easeInOut,
      ).transform(cycle);
      final tail = const Interval(
        0.25,
        1.0,
        curve: Curves.easeInOut,
      ).transform(cycle);
      final rotation = cycle * 2 * math.pi;
      phase = cycle * 4 * math.pi;
      activeStart =
          -math.pi / 2 + rotationOffset + rotation + tail * 2 * math.pi;
      activeSweep = ((0.15 + (head - tail)).clamp(0.08, 0.88)) * 2 * math.pi;
      effectiveAmp = safeAmp;
    }

    if (showTrack) {
      if (activeSweep <= 0.01) {
        canvas.drawCircle(center, baseRadius, trackPaint);
      } else {
        final angularClearance = baseRadius > 0
            ? (trackGap + strokeWidth) / baseRadius
            : 0.0;
        final trackStart = activeStart + activeSweep + angularClearance;
        final trackSweep = math.pi * 2 - activeSweep - (angularClearance * 2);
        if (trackSweep > 0.05) {
          canvas.drawArc(
            Rect.fromCircle(center: center, radius: baseRadius),
            trackStart,
            trackSweep,
            false,
            trackPaint,
          );
        }
      }
    }

    if (activeSweep > 0.01) {
      _drawWavyArc(
        canvas: canvas,
        center: center,
        baseRadius: baseRadius,
        amplitude: effectiveAmp,
        startAngle: activeStart,
        sweepAngle: activeSweep,
        phase: phase,
        paint: activePaint,
      );
    }
  }

  void _drawWavyArc({
    required Canvas canvas,
    required Offset center,
    required double baseRadius,
    required double amplitude,
    required double startAngle,
    required double sweepAngle,
    required double phase,
    required Paint paint,
  }) {
    final fullCircle = sweepAngle >= math.pi * 2 - 0.005;
    if (amplitude <= 0.05) {
      if (fullCircle) {
        canvas.drawCircle(center, baseRadius, paint);
      } else {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: baseRadius),
          startAngle,
          sweepAngle,
          false,
          paint,
        );
      }
      return;
    }

    final arcLength = sweepAngle * math.max(baseRadius, 1.0);
    final steps = math.max(12, (arcLength / 1.4).ceil());
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final theta = startAngle + sweepAngle * (i / steps);
      final r = baseRadius + amplitude * math.sin(waveCount * theta - phase);
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    if (fullCircle) {
      path.close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ExpressiveWavyCircularPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.cycle != cycle ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.amplitude != amplitude ||
        oldDelegate.waveCount != waveCount ||
        oldDelegate.trackGap != trackGap ||
        oldDelegate.rotationOffset != rotationOffset ||
        oldDelegate.showTrack != showTrack ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}

/// Pull-to-refresh wrapper backed by [RefreshIndicator.noSpinner] that displays
/// a floating Pixel pill badge with [ExpressiveWavyCircularIndicator] instead of
/// the legacy material spinner.
class ExpressiveRefreshIndicator extends StatefulWidget {
  const ExpressiveRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.displacement = 16.0,
    this.notificationPredicate,
    this.semanticsLabel,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final double displacement;
  final ScrollNotificationPredicate? notificationPredicate;
  final String? semanticsLabel;

  @override
  State<ExpressiveRefreshIndicator> createState() =>
      _ExpressiveRefreshIndicatorState();
}

class _ExpressiveRefreshIndicatorState
    extends State<ExpressiveRefreshIndicator> {
  static const double _kPullExtent = 96.0;

  double _pullProgress = 0.0;
  bool _isRefreshing = false;

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (_isRefreshing) {
      return false;
    }
    final predicate =
        widget.notificationPredicate ?? defaultScrollNotificationPredicate;
    if (!predicate(notification)) {
      if (_pullProgress > 0) {
        setState(() => _pullProgress = 0.0);
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      if (notification.metrics.pixels < 0) {
        final nextPull = (-notification.metrics.pixels / _kPullExtent).clamp(
          0.0,
          1.25,
        );
        if (nextPull != _pullProgress) {
          setState(() => _pullProgress = nextPull);
        }
      } else if (notification.dragDetails != null && _pullProgress > 0) {
        final nextPull =
            (_pullProgress - (notification.scrollDelta ?? 0.0) / _kPullExtent)
                .clamp(0.0, 1.25);
        if (nextPull != _pullProgress) {
          setState(() => _pullProgress = nextPull);
        }
      }
    } else if (notification is OverscrollNotification) {
      if (notification.overscroll < 0) {
        final delta = -notification.overscroll / _kPullExtent;
        final nextPull = (_pullProgress + delta).clamp(0.0, 1.25);
        if (nextPull != _pullProgress) {
          setState(() => _pullProgress = nextPull);
        }
      }
    } else if (notification is ScrollEndNotification) {
      if (!_isRefreshing && _pullProgress > 0) {
        setState(() => _pullProgress = 0.0);
      }
    }
    return false;
  }

  void _handleStatusChange(RefreshIndicatorStatus? status) {
    switch (status) {
      case RefreshIndicatorStatus.armed:
        HapticFeedback.selectionClick();
        if (_pullProgress < 1.0) {
          setState(() => _pullProgress = 1.0);
        }
      case RefreshIndicatorStatus.snap:
      case RefreshIndicatorStatus.refresh:
        if (!_isRefreshing) {
          setState(() => _isRefreshing = true);
        }
      case RefreshIndicatorStatus.done:
      case RefreshIndicatorStatus.canceled:
        if (_isRefreshing || _pullProgress > 0) {
          setState(() {
            _isRefreshing = false;
            _pullProgress = 0.0;
          });
        }
      case RefreshIndicatorStatus.drag:
      case null:
        break;
    }
  }

  Future<void> _handleRefresh() async {
    if (mounted && !_isRefreshing) {
      setState(() => _isRefreshing = true);
    }
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _pullProgress = 0.0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final visible = _isRefreshing || _pullProgress > 0.02;
    final clampedPull = _pullProgress.clamp(0.0, 1.0);
    final topOffset = _isRefreshing
        ? widget.displacement
        : (-18.0 + (widget.displacement + 18.0) * clampedPull);
    final scale = _isRefreshing ? 1.0 : (0.65 + 0.35 * clampedPull);
    final opacity = _isRefreshing ? 1.0 : (_pullProgress * 1.4).clamp(0.0, 1.0);

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          RefreshIndicator.noSpinner(
            onRefresh: _handleRefresh,
            onStatusChange: _handleStatusChange,
            notificationPredicate:
                widget.notificationPredicate ??
                defaultScrollNotificationPredicate,
            semanticsLabel: widget.semanticsLabel,
            child: widget.child,
          ),
          if (visible)
            Positioned(
              top: topOffset,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Opacity(
                    opacity: opacity,
                    child: Transform.scale(
                      scale: scale,
                      child: SizedBox(
                        key: const ValueKey<String>('expressive_refresh_badge'),
                        width: 44,
                        height: 44,
                        child: ExpressiveGlassSurface(
                          preset: ExpressiveGlassPreset.badge,
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: colorScheme.shadow.withValues(alpha: 0.18),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          child: Center(
                            child: _isRefreshing
                                ? ExpressiveWavyCircularIndicator(
                                    size: 28,
                                    strokeWidth: 3.0,
                                    amplitude: 1.5,
                                    waveCount: 7,
                                    semanticsLabel: widget.semanticsLabel,
                                  )
                                : ExpressiveWavyCircularIndicator(
                                    size: 28,
                                    value: clampedPull,
                                    rotationOffset: clampedPull * math.pi,
                                    strokeWidth: 3.0,
                                    amplitude: 1.5,
                                    waveCount: 7,
                                    animateWave: false,
                                    semanticsLabel: widget.semanticsLabel,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
