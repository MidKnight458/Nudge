/// Locale-aware text normalization helpers for accent- and case-insensitive search.
abstract final class TextNormalizer {
  static final RegExp _combiningMarks = RegExp(r'[\u0300-\u036f]');

  static const Map<String, String> _diacriticMap = <String, String>{
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'ã': 'a',
    'å': 'a',
    'ā': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'ē': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ī': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'õ': 'o',
    'ø': 'o',
    'ō': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ū': 'u',
    'ñ': 'n',
    'ç': 'c',
    'ý': 'y',
    'ÿ': 'y',
    'ž': 'z',
    'š': 's',
    'č': 'c',
  };

  /// Returns a lowercased, trimmed string with Unicode combining diacritics
  /// and Latin accent characters stripped so queries ignore case and accents.
  static String normalizeForSearch(String input) {
    final trimmed = input.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return '';
    }
    final withoutCombining = trimmed.replaceAll(_combiningMarks, '');
    final buffer = StringBuffer();
    for (var i = 0; i < withoutCombining.length; i++) {
      final char = withoutCombining[i];
      buffer.write(_diacriticMap[char] ?? char);
    }
    return buffer.toString();
  }

  /// Returns whether normalized [source] contains normalized [query].
  static bool containsNormalized(String source, String query) {
    final normalizedQuery = normalizeForSearch(query);
    if (normalizedQuery.isEmpty) {
      return true;
    }
    return normalizeForSearch(source).contains(normalizedQuery);
  }
}
