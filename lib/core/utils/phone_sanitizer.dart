import 'dart:ui';

import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Candidate phone entry extracted from a device contact.
class PhoneCandidate {
  const PhoneCandidate({required this.number, required this.label});

  final String number;
  final PhoneLabel label;
}

/// Selectable country option for manual phone number entry.
class PhoneCountryOption {
  const PhoneCountryOption({
    required this.isoCode,
    required this.dialCode,
    required this.nameEs,
    required this.nameEn,
  });

  final IsoCode isoCode;
  final String dialCode;
  final String nameEs;
  final String nameEn;

  String localizedName({required bool isEnglish}) =>
      isEnglish ? nameEn : nameEs;
}

/// Utilities to normalize device and manual phone numbers into WhatsApp-ready
/// international E.164 digit strings (without leading `+`).
abstract final class PhoneSanitizer {
  static const IsoCode defaultFallbackCountry = IsoCode.MX;

  static final List<(IsoCode, String, String)> _commonCountries =
      <(IsoCode, String, String)>[
        (IsoCode.MX, 'México', 'Mexico'),
        (IsoCode.US, 'Estados Unidos', 'United States'),
        (IsoCode.CA, 'Canadá', 'Canada'),
        (IsoCode.ES, 'España', 'Spain'),
        (IsoCode.CO, 'Colombia', 'Colombia'),
        (IsoCode.AR, 'Argentina', 'Argentina'),
        (IsoCode.CL, 'Chile', 'Chile'),
        (IsoCode.PE, 'Perú', 'Peru'),
        (IsoCode.EC, 'Ecuador', 'Ecuador'),
        (IsoCode.GT, 'Guatemala', 'Guatemala'),
        (IsoCode.CR, 'Costa Rica', 'Costa Rica'),
        (IsoCode.PA, 'Panamá', 'Panama'),
        (IsoCode.DO, 'República Dominicana', 'Dominican Republic'),
        (IsoCode.SV, 'El Salvador', 'El Salvador'),
        (IsoCode.HN, 'Honduras', 'Honduras'),
        (IsoCode.NI, 'Nicaragua', 'Nicaragua'),
        (IsoCode.UY, 'Uruguay', 'Uruguay'),
        (IsoCode.PY, 'Paraguay', 'Paraguay'),
        (IsoCode.BO, 'Bolivia', 'Bolivia'),
        (IsoCode.VE, 'Venezuela', 'Venezuela'),
        (IsoCode.BR, 'Brasil', 'Brazil'),
        (IsoCode.GB, 'Reino Unido', 'United Kingdom'),
        (IsoCode.DE, 'Alemania', 'Germany'),
        (IsoCode.FR, 'Francia', 'France'),
        (IsoCode.IT, 'Italia', 'Italy'),
        (IsoCode.PT, 'Portugal', 'Portugal'),
      ];

  static List<PhoneCountryOption>? _cachedCountries;

  /// Resolves an ISO-3166 alpha-2 [countryCode] into an [IsoCode],
  /// falling back to [defaultFallbackCountry] when missing or unrecognized.
  static IsoCode resolveIsoCode(String? countryCode) {
    if (countryCode == null || countryCode.trim().isEmpty) {
      return defaultFallbackCountry;
    }
    final normalized = countryCode.trim().toUpperCase();
    for (final code in IsoCode.values) {
      if (code.name == normalized) {
        return code;
      }
    }
    return defaultFallbackCountry;
  }

  /// Infers the caller's country from the platform locale.
  static IsoCode deviceCallerCountry() {
    final countryCode = PlatformDispatcher.instance.locale.countryCode;
    return resolveIsoCode(countryCode);
  }

  /// Returns the international dial prefix (`+52`, `+1`, etc.) for [country].
  static String dialCodeFor(IsoCode country) {
    final code = PhoneNumber(isoCode: country, nsn: '').countryCode;
    return '+$code';
  }

  /// Returns the flag emoji for [country] using Regional Indicator Symbols.
  static String flagEmojiFor(IsoCode country) {
    final code = country.name.toUpperCase();
    if (code.length != 2) {
      return '🌐';
    }
    final first = code.codeUnitAt(0);
    final second = code.codeUnitAt(1);
    if (first < 0x41 || first > 0x5A || second < 0x41 || second > 0x5A) {
      return '🌐';
    }
    return String.fromCharCodes(<int>[
      0x1F1E6 + (first - 0x41),
      0x1F1E6 + (second - 0x41),
    ]);
  }

  /// Returns prioritized common countries followed by all remaining countries.
  static List<PhoneCountryOption> allCountryOptions() {
    if (_cachedCountries != null) {
      return _cachedCountries!;
    }
    final seen = <IsoCode>{};
    final result = <PhoneCountryOption>[];

    for (final entry in _commonCountries) {
      seen.add(entry.$1);
      result.add(
        PhoneCountryOption(
          isoCode: entry.$1,
          dialCode: dialCodeFor(entry.$1),
          nameEs: entry.$2,
          nameEn: entry.$3,
        ),
      );
    }

    final remaining =
        IsoCode.values
            .where((IsoCode code) => !seen.contains(code))
            .map(
              (IsoCode code) => PhoneCountryOption(
                isoCode: code,
                dialCode: dialCodeFor(code),
                nameEs: code.name,
                nameEn: code.name,
              ),
            )
            .toList()
          ..sort(
            (PhoneCountryOption a, PhoneCountryOption b) =>
                a.isoCode.name.compareTo(b.isoCode.name),
          );

    result.addAll(remaining);
    _cachedCountries = List<PhoneCountryOption>.unmodifiable(result);
    return _cachedCountries!;
  }

  /// Infers the most common country code among explicit international phone
  /// numbers (starting with `+` or `00`), falling back to [fallback] or device
  /// locale. Prevents defaulting to `+1` on `en_US`-locale devices when the
  /// user's contacts are predominantly in another region (e.g. Mexico `+52`).
  static IsoCode inferDominantCountry(
    Iterable<String> rawPhones, {
    IsoCode? fallback,
  }) {
    final baseFallback = fallback ?? deviceCallerCountry();
    final counts = <IsoCode, int>{};

    for (final raw in rawPhones) {
      final trimmed = raw.trim();
      if (!trimmed.startsWith('+') && !trimmed.startsWith('00')) {
        continue;
      }
      try {
        final parsed = PhoneNumber.parse(trimmed);
        if (parsed.isValid() || parsed.isValidLength()) {
          counts[parsed.isoCode] = (counts[parsed.isoCode] ?? 0) + 1;
        }
      } on PhoneNumberException {
        // Ignore unparseable entries.
      }
    }

    if (counts.isEmpty) {
      return baseFallback;
    }

    var bestCountry = baseFallback;
    var bestCount = 0;
    for (final entry in counts.entries) {
      if (entry.value > bestCount ||
          (entry.value == bestCount && entry.key == baseFallback)) {
        bestCount = entry.value;
        bestCountry = entry.key;
      }
    }
    return bestCountry;
  }

  /// Detects a country code from user-typed [rawPhone] when an explicit `+`/`00`
  /// prefix is typed or when an 11–15 digit international number doesn't match
  /// [currentCountry] locally (e.g. `524611234567`).
  static IsoCode? detectCountryFromInput(
    String rawPhone, {
    IsoCode? currentCountry,
  }) {
    final trimmed = rawPhone.trim();
    if (trimmed.isEmpty || RegExp(r'[a-zA-Z]').hasMatch(trimmed)) {
      return null;
    }
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return null;
    }

    final hasExplicitPrefix =
        trimmed.startsWith('+') || trimmed.startsWith('00');
    if (hasExplicitPrefix) {
      if (digitsOnly.length >= 6) {
        try {
          final parsed = PhoneNumber.parse(trimmed);
          if (parsed.isValid() || parsed.isValidLength()) {
            return parsed.isoCode;
          }
          return parsed.isoCode;
        } on PhoneNumberException {
          // Fall through to prefix match below.
        }
      }
      final dialDigits = trimmed.startsWith('00')
          ? digitsOnly.substring(2)
          : digitsOnly;
      if (dialDigits.isNotEmpty) {
        for (final entry in _commonCountries) {
          final dial = dialCodeFor(entry.$1).substring(1);
          if (dialDigits == dial) {
            return entry.$1;
          }
        }
      }
      return null;
    }

    if (digitsOnly.length >= 11 && digitsOnly.length <= 15) {
      final baseline = currentCountry ?? deviceCallerCountry();
      try {
        final asLocal = PhoneNumber.parse(trimmed, callerCountry: baseline);
        if (asLocal.isValid()) {
          return null;
        }
      } on PhoneNumberException {
        // Check international form below.
      }
      try {
        final asIntl = PhoneNumber.parse('+$digitsOnly');
        if (asIntl.isValid()) {
          return asIntl.isoCode;
        }
      } on PhoneNumberException {
        return null;
      }
    }
    return null;
  }

  /// Normalizes [rawOrE164] to a canonical digit key for equality and
  /// duplicate comparisons, normalizing legacy Mexican `521` mobile prefixes
  /// to `52`.
  static String canonicalPhoneKey(String rawOrE164) {
    final digits = rawOrE164.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 13 && digits.startsWith('521')) {
      return '52${digits.substring(3)}';
    }
    return digits;
  }

  /// Normalizes [rawPhone] to an E.164 digit string without `+`
  /// (e.g. `524611234567`). Returns `null` if [rawPhone] is empty or invalid.
  static String? sanitizeToE164Digits(
    String rawPhone, {
    IsoCode? callerCountry,
  }) {
    final trimmed = rawPhone.trim();
    if (trimmed.isEmpty || RegExp(r'[a-zA-Z]').hasMatch(trimmed)) {
      return null;
    }

    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 7) {
      return null;
    }

    final resolvedCountry = callerCountry ?? deviceCallerCountry();
    final hasExplicitPrefix =
        trimmed.startsWith('+') || trimmed.startsWith('00');
    try {
      var parsed = PhoneNumber.parse(trimmed, callerCountry: resolvedCountry);
      if (!hasExplicitPrefix &&
          !parsed.isValid() &&
          digitsOnly.length >= 10 &&
          digitsOnly.length <= 15) {
        try {
          final intlParsed = PhoneNumber.parse('+$digitsOnly');
          if (intlParsed.isValid()) {
            parsed = intlParsed;
          }
        } on PhoneNumberException {
          // Keep local parse attempt when international parsing throws.
        }
      }
      if (!parsed.isValid() && !parsed.isValidLength()) {
        return null;
      }
      final e164Digits = parsed.international.replaceAll(RegExp(r'[^0-9]'), '');
      if (e164Digits.length < 7 || e164Digits.length > 15) {
        return null;
      }
      return e164Digits;
    } on PhoneNumberException {
      return null;
    }
  }

  /// Formats an E.164 digit string or raw phone for readable UI presentation.
  static String formatForDisplay(String rawOrE164, {IsoCode? callerCountry}) {
    final trimmed = rawOrE164.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    final candidate =
        trimmed.startsWith('+') || RegExp(r'[^0-9]').hasMatch(trimmed)
        ? trimmed
        : '+$trimmed';

    try {
      final parsed = PhoneNumber.parse(
        candidate,
        callerCountry: callerCountry ?? deviceCallerCountry(),
      );
      if (parsed.isValid() || parsed.isValidLength()) {
        return '+${parsed.countryCode} ${parsed.formatNsn()}';
      }
    } on PhoneNumberException {
      // Fall back to the original string if parsing fails.
    }
    return trimmed;
  }

  /// Selects the preferred phone from [candidates], prioritizing mobile/cell
  /// labels before falling back to the first valid number.
  static ({String rawPhone, String phoneE164})? selectPreferredPhone(
    List<PhoneCandidate> candidates, {
    IsoCode? callerCountry,
  }) {
    if (candidates.isEmpty) {
      return null;
    }

    final sorted = List<PhoneCandidate>.of(candidates)
      ..sort(
        (a, b) => _labelPriority(a.label).compareTo(_labelPriority(b.label)),
      );

    for (final candidate in sorted) {
      final e164 = sanitizeToE164Digits(
        candidate.number,
        callerCountry: callerCountry,
      );
      if (e164 != null) {
        return (rawPhone: candidate.number.trim(), phoneE164: e164);
      }
    }
    return null;
  }

  static int _labelPriority(PhoneLabel label) {
    return switch (label) {
      PhoneLabel.mobile => 0,
      PhoneLabel.workMobile => 1,
      PhoneLabel.iPhone => 2,
      PhoneLabel.main => 3,
      _ => 4,
    };
  }
}
