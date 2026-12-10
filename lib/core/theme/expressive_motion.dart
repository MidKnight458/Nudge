import 'package:material_ui/material_ui.dart';

/// Material 3 Expressive motion tokens backed by [Springs], [Durations], and
/// [Easing], paired with platform reduced-motion awareness.
abstract final class ExpressiveMotion {
  static const SpringDescription spatialDefault =
      Springs.expressiveDefaultSpatial;
  static const SpringDescription spatialFast = Springs.expressiveFastSpatial;
  static const SpringDescription effectsDefault =
      Springs.standardDefaultEffects;

  static const Duration fastDuration = Durations.short4;
  static const Duration standardDuration = Durations.medium1;
  static const Duration emphasizeDuration = Durations.medium2;

  static const Curve spatialCurve = Easing.emphasizedDecelerate;
  static const Curve standardCurve = Easing.standard;

  /// Returns `true` when the user has enabled reduced motion in OS settings.
  static bool isReduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// Returns `Duration.zero` under reduced motion, or [normal] otherwise.
  static Duration duration(
    BuildContext context, [
    Duration normal = standardDuration,
  ]) => isReduced(context) ? Duration.zero : normal;

  /// Returns [Curves.linear] under reduced motion, or [normal] otherwise.
  static Curve curve(BuildContext context, [Curve normal = spatialCurve]) =>
      isReduced(context) ? Curves.linear : normal;
}
