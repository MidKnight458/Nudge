import 'package:material_ui/material_ui.dart';

/// Material 3 Expressive geometry tokens modeled after Google Pixel UI.
abstract final class PixelShapes {
  static const double cardRadius = 24.0;
  static const double groupedInnerRadius = 6.0;
  static const double groupedGap = 3.0;
  static const double squircleIconRadius = 14.0;
  static const double floatingDockRadius = 28.0;
  static const double fabExpressiveRadius = 20.0;
  static const double bottomSheetRadius = 28.0;
  static const double dialogRadius = 28.0;
  static const double inputRadius = 16.0;
  static const double fabRadius = 16.0;
  static const double chipRadius = 14.0;
  static const double pillRadius = 999.0;

  static const BorderRadius cardBorderRadius = BorderRadius.all(
    Radius.circular(cardRadius),
  );
  static const BorderRadius bottomSheetBorderRadius = BorderRadius.vertical(
    top: Radius.circular(bottomSheetRadius),
  );
  static const BorderRadius dialogBorderRadius = BorderRadius.all(
    Radius.circular(dialogRadius),
  );
  static const BorderRadius inputBorderRadius = BorderRadius.all(
    Radius.circular(inputRadius),
  );
  static const BorderRadius fabBorderRadius = BorderRadius.all(
    Radius.circular(fabRadius),
  );
  static const BorderRadius chipBorderRadius = BorderRadius.all(
    Radius.circular(chipRadius),
  );
  static const BorderRadius pillBorderRadius = BorderRadius.all(
    Radius.circular(pillRadius),
  );
  static const BorderRadius squircleIconBorderRadius = BorderRadius.all(
    Radius.circular(squircleIconRadius),
  );
  static const BorderRadius floatingDockBorderRadius = BorderRadius.all(
    Radius.circular(floatingDockRadius),
  );
  static const BorderRadius fabExpressiveBorderRadius = BorderRadius.all(
    Radius.circular(fabExpressiveRadius),
  );
  static const BorderRadius selectedDayBorderRadius = BorderRadius.all(
    Radius.circular(18.0),
  );
  static const BorderRadius unselectedDayBorderRadius = BorderRadius.all(
    Radius.circular(28.0),
  );

  static const RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: cardBorderRadius,
  );
  static const RoundedRectangleBorder bottomSheetShape = RoundedRectangleBorder(
    borderRadius: bottomSheetBorderRadius,
  );
  static const RoundedRectangleBorder dialogShape = RoundedRectangleBorder(
    borderRadius: dialogBorderRadius,
  );
  static const RoundedRectangleBorder fabShape = RoundedRectangleBorder(
    borderRadius: fabBorderRadius,
  );
  static const RoundedRectangleBorder chipShape = RoundedRectangleBorder(
    borderRadius: chipBorderRadius,
  );
  static const StadiumBorder pillShape = StadiumBorder();

  /// Computes horizontal padding that caps content width on medium/expanded
  /// screens while preserving [minPadding] on compact phones.
  static double centeredHorizontalPadding(
    double availableWidth, {
    double maxContentWidth = 760,
    double minPadding = 16,
  }) {
    if (availableWidth > maxContentWidth + minPadding * 2) {
      return (availableWidth - maxContentWidth) / 2;
    }
    return minPadding;
  }

  /// Asymmetric Android 16 Pixel Expressive corner radius for segmented items
  /// inside a grouped list (`24dp` outer, `6dp` inner).
  static BorderRadius segmentedItemRadius(int index, int count) {
    if (count <= 1) {
      return cardBorderRadius;
    }
    if (index == 0) {
      return const BorderRadius.vertical(
        top: Radius.circular(cardRadius),
        bottom: Radius.circular(groupedInnerRadius),
      );
    }
    if (index == count - 1) {
      return const BorderRadius.vertical(
        top: Radius.circular(groupedInnerRadius),
        bottom: Radius.circular(cardRadius),
      );
    }
    return const BorderRadius.all(Radius.circular(groupedInnerRadius));
  }
}
