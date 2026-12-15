import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/theme/appearance_preferences.dart';
import 'package:nudge/features/appointments/data/local_appointments_datasource.dart';
import 'package:nudge/features/appointments/presentation/controllers/appointments_controller.dart';

/// Persistence contract for device-local appearance preferences.
abstract interface class AppearancePreferencesStore {
  Future<AppearancePreferences> read();

  Future<void> write(AppearancePreferences prefs);
}

/// Drift-backed [AppearancePreferencesStore] persisted inside `SyncMetadata`.
class DriftAppearancePreferencesStore implements AppearancePreferencesStore {
  DriftAppearancePreferencesStore(this._localDatasource);

  final LocalAppointmentsDatasource _localDatasource;

  @override
  Future<AppearancePreferences> read() {
    return _localDatasource.getAppearancePreferences();
  }

  @override
  Future<void> write(AppearancePreferences prefs) {
    return _localDatasource.saveAppearancePreferences(prefs);
  }
}

final appearancePreferencesStoreProvider = Provider<AppearancePreferencesStore>(
  (Ref ref) {
    return DriftAppearancePreferencesStore(
      ref.watch(localAppointmentsDatasourceProvider),
    );
  },
);

/// Manages app theme mode, system dynamic colors, accent seed color, and
/// AMOLED pitch-black dark mode with instant UI updates.
class AppearanceController extends Notifier<AppearancePreferences> {
  bool _disposed = false;
  bool _hasLocalMutation = false;

  @override
  AppearancePreferences build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
    });
    Future<void>.microtask(_loadInitial);
    return const AppearancePreferences();
  }

  AppearancePreferencesStore get _store =>
      ref.read(appearancePreferencesStoreProvider);

  Future<void> _loadInitial() async {
    try {
      final loaded = await _store.read();
      if (_disposed || _hasLocalMutation) {
        return;
      }
      state = loaded;
    } catch (_) {
      // Fall back to default appearance preferences cleanly when storage is
      // unavailable in isolated tests.
    }
  }

  Future<void> _apply(AppearancePreferences next) async {
    _hasLocalMutation = true;
    state = next;
    try {
      await _store.write(next);
    } catch (_) {
      // Keep UI responsive even if persistence fails.
    }
  }

  /// Updates the active [ThemeMode] (`system`, `light`, or `dark`).
  Future<void> setThemeMode(ThemeMode mode) =>
      _apply(state.copyWith(themeMode: mode));

  /// Toggles whether Material You wallpaper dynamic colors are used.
  Future<void> setUseDynamicColor(bool enabled) =>
      _apply(state.copyWith(useDynamicColor: enabled));

  /// Selects a fixed seed color preset and disables dynamic system colors.
  Future<void> selectSeedColor(int colorValue) => _apply(
    state.copyWith(useDynamicColor: false, seedColorValue: colorValue),
  );

  /// Toggles true pitch-black (`#000000`) AMOLED surfaces for dark mode.
  Future<void> setUseAmoledBlack(bool enabled) =>
      _apply(state.copyWith(useAmoledBlack: enabled));
}

final appearanceControllerProvider =
    NotifierProvider<AppearanceController, AppearancePreferences>(
      AppearanceController.new,
    );
