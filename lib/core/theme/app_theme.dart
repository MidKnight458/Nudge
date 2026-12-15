import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';

/// Builds Nudge's Pixel Material 3 Expressive light and dark themes.
abstract final class AppTheme {
  static const Color fallbackSeedColor = Color(
    AppConstants.fallbackSeedColorValue,
  );

  /// Resolves a harmonized [ColorScheme] using Monet dynamic colors when
  /// available, falling back to [seedColor] (or Pixel Blue `#1A73E8`), and
  /// optionally applying pitch-black `#000000` AMOLED surfaces in dark mode.
  static ColorScheme resolveColorScheme({
    required Brightness brightness,
    ColorScheme? dynamicScheme,
    Color? seedColor,
    bool amoledBlack = false,
  }) {
    final ColorScheme base = dynamicScheme != null
        ? dynamicScheme.harmonized()
        : ColorScheme.fromSeed(
            seedColor: seedColor ?? fallbackSeedColor,
            brightness: brightness,
          );
    if (brightness == Brightness.dark && amoledBlack) {
      return applyAmoledBlackSurfaces(base);
    }
    return base;
  }

  /// Replaces dark gray Material surface tones with true pitch black (`#000000`)
  /// canvas surfaces and subtle charcoal cards for AMOLED displays.
  static ColorScheme applyAmoledBlackSurfaces(ColorScheme darkScheme) {
    return darkScheme.copyWith(
      surface: const Color(0xFF000000),
      surfaceDim: const Color(0xFF000000),
      surfaceContainerLowest: const Color(0xFF000000),
      surfaceContainerLow: const Color(0xFF0A0A0D),
      surfaceContainer: const Color(0xFF121216),
      surfaceContainerHigh: const Color(0xFF1A1A20),
      surfaceContainerHighest: const Color(0xFF24242C),
      surfaceBright: const Color(0xFF2C2C36),
    );
  }

  /// High-contrast surface for lifted cards and grouped tiles.
  static Color cardSurfaceColor(ColorScheme colorScheme) =>
      colorScheme.brightness == Brightness.dark
      ? colorScheme.surfaceContainer
      : colorScheme.surfaceContainerLowest;

  /// Soft tonal background canvas contrasting against [cardSurfaceColor].
  static Color canvasColor(ColorScheme colorScheme) =>
      colorScheme.brightness == Brightness.dark
      ? colorScheme.surface
      : colorScheme.surfaceContainerLow;

  /// Creates the full Material 3 Expressive [ThemeData] for [brightness].
  static ThemeData buildTheme({
    required Brightness brightness,
    ColorScheme? dynamicScheme,
    Color? seedColor,
    bool amoledBlack = false,
  }) {
    final colorScheme = resolveColorScheme(
      brightness: brightness,
      dynamicScheme: dynamicScheme,
      seedColor: seedColor,
      amoledBlack: amoledBlack,
    );
    final isDark = brightness == Brightness.dark;
    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
    );

    final textTheme = _buildExpressiveTextTheme(
      baseTheme.textTheme,
      colorScheme,
    );
    final surfaceCard = cardSurfaceColor(colorScheme);
    final backgroundCanvas = canvasColor(colorScheme);
    final morphingButtonShape =
        WidgetStateProperty.resolveWith<OutlinedBorder?>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.pressed)) {
            return const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
            );
          }
          return PixelShapes.pillShape;
        });

    return baseTheme.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: backgroundCanvas,
      appBarTheme: AppBarThemeData(
        backgroundColor: backgroundCanvas,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          color: colorScheme.onSurface,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: PixelShapes.cardShape,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: PixelShapes.bottomSheetShape,
        showDragHandle: true,
        dragHandleColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
        dragHandleSize: const Size(36, 4),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: PixelShapes.dialogShape,
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          color: colorScheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 3,
        highlightElevation: 5,
        shape: const RoundedRectangleBorder(
          borderRadius: PixelShapes.fabExpressiveBorderRadius,
        ),
        extendedTextStyle: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 0.1,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ).copyWith(shape: morphingButtonShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: colorScheme.outlineVariant),
        ).copyWith(shape: morphingButtonShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: PixelShapes.pillShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: const IconButtonThemeData(
        variant: StyleVariant.material3Expressive,
      ),
      elevatedButtonTheme: const ElevatedButtonThemeData(
        variant: StyleVariant.material3Expressive,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        // Opt into Material 3's 2024+ progress indicator appearance (track gap,
        // rounded caps, and stop indicator).
        // ignore: deprecated_member_use
        year2023: false,
      ),
      sliderTheme: const SliderThemeData(
        // Opt into Material 3's 2024+ slider handle thumb and gapped track.
        // ignore: deprecated_member_use
        year2023: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: PixelShapes.pillShape,
        height: 70,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>((
          Set<WidgetState> states,
        ) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((
          Set<WidgetState> states,
        ) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        useIndicator: true,
        indicatorColor: colorScheme.primaryContainer,
        indicatorShape: PixelShapes.pillShape,
        selectedIconTheme: IconThemeData(color: colorScheme.onPrimaryContainer),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w800,
          color: colorScheme.primary,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: surfaceCard,
          foregroundColor: colorScheme.onSurfaceVariant,
          selectedBackgroundColor: colorScheme.primaryContainer,
          selectedForegroundColor: colorScheme.onPrimaryContainer,
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
          shape: PixelShapes.pillShape,
          textStyle: textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          minimumSize: const Size(0, 44),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith<Icon?>((
          Set<WidgetState> states,
        ) {
          return states.contains(WidgetState.selected)
              ? const Icon(Icons.check_rounded)
              : const Icon(Icons.close_rounded);
        }),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.onSurfaceVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: PixelShapes.inputBorderRadius,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceCard,
        selectedColor: colorScheme.primaryContainer,
        shape: PixelShapes.pillShape,
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
        labelStyle: textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.55 : 0.45,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: PixelShapes.inputBorderRadius,
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: PixelShapes.inputBorderRadius,
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: PixelShapes.inputBorderRadius,
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: PixelShapes.inputBorderRadius,
          borderSide: BorderSide(color: colorScheme.error),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        thickness: 1,
        space: 1,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static TextTheme _buildExpressiveTextTheme(
    TextTheme base,
    ColorScheme colorScheme,
  ) {
    return base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: colorScheme.onSurface,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: colorScheme.onSurface,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: colorScheme.onSurface,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.25,
        color: colorScheme.onSurface,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurfaceVariant,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        color: colorScheme.onSurface,
        height: 1.35,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        color: colorScheme.onSurfaceVariant,
        height: 1.35,
      ),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
