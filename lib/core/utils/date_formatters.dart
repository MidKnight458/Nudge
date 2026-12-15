import 'package:intl/intl.dart';

/// Locale-aware date and time formatting helpers for Nudge (`es` & `en`).
abstract final class DateFormatters {
  static String _activeLocale = 'es';

  static final Map<String, DateFormat> _timeFormats = <String, DateFormat>{};
  static final Map<String, DateFormat> _shortDateFormats =
      <String, DateFormat>{};
  static final Map<String, DateFormat> _fullDateFormats =
      <String, DateFormat>{};
  static final Map<String, DateFormat> _dayNumberFormats =
      <String, DateFormat>{};
  static final Map<String, DateFormat> _weekdayShortFormats =
      <String, DateFormat>{};
  static final Map<String, DateFormat> _monthYearFormats =
      <String, DateFormat>{};
  static final Map<String, DateFormat> _compactDateTimeFormats =
      <String, DateFormat>{};

  static String get activeLocale => _activeLocale;

  /// Sets the active app locale (`'es'` or `'en'`) for subsequent formatting.
  static void setLocale(String languageCode) {
    _activeLocale = _normalizeLocale(languageCode);
  }

  static String _normalizeLocale(String? languageCode) {
    if (languageCode != null && languageCode.toLowerCase().startsWith('en')) {
      return 'en';
    }
    return 'es';
  }

  static DateFormat _timeFormatFor(String loc) =>
      _timeFormats.putIfAbsent(loc, () => DateFormat('HH:mm', loc));

  static DateFormat _shortDateFormatFor(String loc) =>
      _shortDateFormats.putIfAbsent(
        loc,
        () => DateFormat(loc == 'en' ? 'MMM d, yyyy' : 'd MMM yyyy', loc),
      );

  static DateFormat _fullDateFormatFor(String loc) =>
      _fullDateFormats.putIfAbsent(
        loc,
        () =>
            DateFormat(loc == 'en' ? 'EEEE, MMMM d' : "EEEE d 'de' MMMM", loc),
      );

  static DateFormat _dayNumberFormatFor(String loc) =>
      _dayNumberFormats.putIfAbsent(loc, () => DateFormat('d', loc));

  static DateFormat _weekdayShortFormatFor(String loc) =>
      _weekdayShortFormats.putIfAbsent(loc, () => DateFormat('EEE', loc));

  static DateFormat _monthYearFormatFor(String loc) =>
      _monthYearFormats.putIfAbsent(loc, () => DateFormat('MMMM yyyy', loc));

  static DateFormat _compactDateTimeFormatFor(String loc) =>
      _compactDateTimeFormats.putIfAbsent(
        loc,
        () => DateFormat(loc == 'en' ? 'MMM d, HH:mm' : 'd MMM, HH:mm', loc),
      );

  /// Formats a [DateTime] as 24-hour time (`HH:mm`).
  static String formatTime(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    return _timeFormatFor(loc).format(dateTime.toLocal());
  }

  /// Formats a [DateTime] as a concise date (`27 nov 2026` / `Nov 27, 2026`).
  static String formatShortDate(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    return _shortDateFormatFor(loc).format(dateTime.toLocal());
  }

  /// Formats a [DateTime] with capitalized weekday and full month name.
  static String formatFullDate(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    return _capitalize(_fullDateFormatFor(loc).format(dateTime.toLocal()));
  }

  /// Formats the day-of-month number (`27`).
  static String formatDayNumber(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    return _dayNumberFormatFor(loc).format(dateTime.toLocal());
  }

  /// Formats an abbreviated uppercase-initial weekday (`Lun` / `Mon`).
  static String formatWeekdayShort(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    final formatted = _weekdayShortFormatFor(loc)
        .format(dateTime.toLocal())
        .replaceAll('.', '');
    return _capitalize(formatted);
  }

  /// Formats month and year (`Noviembre 2026` / `November 2026`).
  static String formatMonthYear(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    return _capitalize(_monthYearFormatFor(loc).format(dateTime.toLocal()));
  }

  /// Formats compact date and time (`27 nov, 14:30` / `Nov 27, 14:30`).
  static String formatCompactDateTime(DateTime dateTime, {String? locale}) {
    final loc = locale != null ? _normalizeLocale(locale) : _activeLocale;
    return _compactDateTimeFormatFor(loc).format(dateTime.toLocal());
  }

  /// Formats short date with year and 24-hour time (`27 nov 2026, 14:30` / `Nov 27, 2026, 14:30`).
  static String formatShortDateTime(DateTime dateTime, {String? locale}) =>
      '${formatShortDate(dateTime, locale: locale)}, ${formatTime(dateTime, locale: locale)}';

  /// Formats a time range (`10:00 - 11:00`).
  static String formatTimeRange(DateTime start, DateTime end) =>
      '${formatTime(start)} - ${formatTime(end)}';

  /// Returns whether two [DateTime] instances fall on the same local calendar day.
  static bool isSameDay(DateTime a, DateTime b) {
    final localA = a.toLocal();
    final localB = b.toLocal();
    return localA.year == localB.year &&
        localA.month == localB.month &&
        localA.day == localB.day;
  }

  /// Returns `00:00:00.000` in local time for [date].
  static DateTime startOfDay(DateTime date) {
    final local = date.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Returns the exclusive end boundary (start of next local day) for [date].
  static DateTime endOfDay(DateTime date) {
    final start = startOfDay(date);
    return DateTime(start.year, start.month, start.day + 1);
  }

  /// Returns `[tomorrowStart, dayAfterTomorrowStart)` in local time.
  static ({DateTime start, DateTime end}) tomorrowRange([DateTime? now]) {
    final base = startOfDay(now ?? DateTime.now());
    final tomorrowStart = DateTime(base.year, base.month, base.day + 1);
    final tomorrowEnd = DateTime(base.year, base.month, base.day + 2);
    return (start: tomorrowStart, end: tomorrowEnd);
  }

  static String _capitalize(String value) {
    if (value.isEmpty) {
      return value;
    }
    return value[0].toUpperCase() + value.substring(1);
  }
}
