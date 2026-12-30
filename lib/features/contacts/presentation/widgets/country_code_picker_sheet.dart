import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/l10n/app_localizations.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/utils/phone_sanitizer.dart';
import 'package:nudge/core/utils/text_normalizer.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Expressive searchable modal sheet for selecting a phone country prefix.
class CountryCodePickerSheet extends StatefulWidget {
  const CountryCodePickerSheet({super.key, required this.selectedCountry});

  final IsoCode selectedCountry;

  static Future<IsoCode?> show(
    BuildContext context, {
    required IsoCode selectedCountry,
  }) {
    return showExpressiveGlassBottomSheet<IsoCode>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      wrapInContainer: false,
      builder: (_) => CountryCodePickerSheet(selectedCountry: selectedCountry),
    );
  }

  @override
  State<CountryCodePickerSheet> createState() => _CountryCodePickerSheetState();
}

class _CountryCodePickerSheetState extends State<CountryCodePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final options = PhoneSanitizer.allCountryOptions();

    final normalizedQuery = TextNormalizer.normalizeForSearch(_query);
    final filtered = normalizedQuery.isEmpty
        ? options
        : options
              .where((PhoneCountryOption option) {
                final localized = option.localizedName(
                  isEnglish: l10n.isEnglish,
                );
                return TextNormalizer.containsNormalized(
                      localized,
                      normalizedQuery,
                    ) ||
                    TextNormalizer.containsNormalized(
                      option.nameEn,
                      normalizedQuery,
                    ) ||
                    TextNormalizer.containsNormalized(
                      option.nameEs,
                      normalizedQuery,
                    ) ||
                    TextNormalizer.containsNormalized(
                      option.isoCode.name,
                      normalizedQuery,
                    ) ||
                    option.dialCode.contains(
                      normalizedQuery.replaceAll(' ', ''),
                    );
              })
              .toList(growable: false);

    final viewInsets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (BuildContext context, ScrollController scrollController) {
          return ExpressiveGlassSheetContainer(
            expand: true,
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Text(
                      l10n.selectCountryTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      onChanged: (String value) {
                        setState(() => _query = value);
                      },
                      decoration: InputDecoration(
                        hintText: l10n.searchCountryHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                tooltip: l10n.clearSearchTooltip,
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              l10n.noCountriesFound,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: filtered.length,
                            itemBuilder: (BuildContext context, int index) {
                              final option = filtered[index];
                              final selected =
                                  option.isoCode == widget.selectedCountry;
                              final flag = PhoneSanitizer.flagEmojiFor(
                                option.isoCode,
                              );
                              final name = option.localizedName(
                                isEnglish: l10n.isEnglish,
                              );

                              return ListTile(
                                selected: selected,
                                leading: Text(
                                  flag,
                                  style: const TextStyle(fontSize: 22),
                                ),
                                title: Text('$name (${option.isoCode.name})'),
                                trailing: Text(
                                  option.dialCode,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: selected
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  Navigator.of(context).pop(option.isoCode);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
