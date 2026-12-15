import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/constants/app_constants.dart';

/// Named Material 3 accent seed color preset for user personalization.
@immutable
class AppThemeColorPreset {
  const AppThemeColorPreset({
    required this.id,
    required this.colorValue,
    required this.nameEs,
    required this.nameEn,
  });

  final String id;
  final int colorValue;
  final String nameEs;
  final String nameEn;

  Color get color => Color(colorValue);

  String labelFor({required bool isEnglish}) => isEnglish ? nameEn : nameEs;
}

/// Device-local visual theme preferences preserved across Google account
/// switches.
@immutable
class AppearancePreferences {
  const AppearancePreferences({
    this.themeMode = ThemeMode.system,
    this.useDynamicColor = true,
    this.seedColorValue = AppConstants.fallbackSeedColorValue,
    this.useAmoledBlack = false,
  });

  final ThemeMode themeMode;
  final bool useDynamicColor;
  final int seedColorValue;
  final bool useAmoledBlack;

  /// Curated accent palette used when system dynamic colors are disabled or
  /// unavailable on the current OS/device.
  static const List<AppThemeColorPreset> colorPresets = <AppThemeColorPreset>[
    AppThemeColorPreset(
      id: 'pixel_blue',
      colorValue: AppConstants.fallbackSeedColorValue,
      nameEs: 'Azul Pixel',
      nameEn: 'Pixel Blue',
    ),
    AppThemeColorPreset(
      id: 'indigo',
      colorValue: 0xFF4F46E5,
      nameEs: 'Índigo',
      nameEn: 'Indigo',
    ),
    AppThemeColorPreset(
      id: 'violet',
      colorValue: 0xFF7C3AED,
      nameEs: 'Violeta',
      nameEn: 'Violet',
    ),
    AppThemeColorPreset(
      id: 'rose',
      colorValue: 0xFFE11D48,
      nameEs: 'Rosa',
      nameEn: 'Rose',
    ),
    AppThemeColorPreset(
      id: 'coral',
      colorValue: 0xFFEA580C,
      nameEs: 'Coral',
      nameEn: 'Coral',
    ),
    AppThemeColorPreset(
      id: 'amber',
      colorValue: 0xFFD97706,
      nameEs: 'Ámbar',
      nameEn: 'Amber',
    ),
    AppThemeColorPreset(
      id: 'emerald',
      colorValue: 0xFF059669,
      nameEs: 'Esmeralda',
      nameEn: 'Emerald',
    ),
    AppThemeColorPreset(
      id: 'teal',
      colorValue: 0xFF0D9488,
      nameEs: 'Turquesa',
      nameEn: 'Teal',
    ),
  ];

  Color get seedColor => Color(seedColorValue);

  String get themeModeDbValue => switch (themeMode) {
    ThemeMode.system => 'system',
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
  };

  static ThemeMode parseThemeMode(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static AppThemeColorPreset presetForColor(int colorValue) {
    for (final preset in colorPresets) {
      if (preset.colorValue == colorValue) {
        return preset;
      }
    }
    return colorPresets.first;
  }

  AppearancePreferences copyWith({
    ThemeMode? themeMode,
    bool? useDynamicColor,
    int? seedColorValue,
    bool? useAmoledBlack,
  }) {
    return AppearancePreferences(
      themeMode: themeMode ?? this.themeMode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      seedColorValue: seedColorValue ?? this.seedColorValue,
      useAmoledBlack: useAmoledBlack ?? this.useAmoledBlack,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppearancePreferences &&
        other.themeMode == themeMode &&
        other.useDynamicColor == useDynamicColor &&
        other.seedColorValue == seedColorValue &&
        other.useAmoledBlack == useAmoledBlack;
  }

  @override
  int get hashCode =>
      Object.hash(themeMode, useDynamicColor, seedColorValue, useAmoledBlack);
}
