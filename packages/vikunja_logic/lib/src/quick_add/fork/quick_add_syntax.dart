import 'package:meta/meta.dart';
import 'package:vikunja_logic/src/quick_add/parsed_task_text.dart';
import 'package:vikunja_logic/src/quick_add/quick_add_parser.dart';

/// A language whose words the fork's quick add reads.
enum QuickAddLanguage {
  english('en'),
  german('de');

  new(this.wireName);

  final String wireName;

  /// The languages [chosen] in the user's settings, those nobody knows left
  /// out; without a choice English and those of the [interfaces], as on the
  /// web.
  static Set<QuickAddLanguage> resolve(
    List<String>? chosen, {
    required Set<String> interfaces,
  }) => {
    for (final language in values)
      if (chosen?.contains(language.wireName) ??
          (language == english || interfaces.contains(language.wireName)))
        language,
  };
}

/// How the fork's web app and this app read `7/12`; with dots the day
/// always comes first.
enum QuickAddDateOrder {
  dayFirst('dayFirst'),
  monthFirst('monthFirst');

  new(this.wireName);

  final String wireName;

  /// How people write dates in numbers there.
  static QuickAddDateOrder of({required String language, String? region}) =>
      _monthFirstRegions.contains(region ?? (language == 'en' ? 'US' : ''))
      ? monthFirst
      : dayFirst;

  static const _monthFirstRegions = {'US', 'CA', 'PH', 'ZA'};

  static QuickAddDateOrder? fromWire(Object? value) =>
      values.where((order) => order.wireName == value).firstOrNull;
}

/// What the fork's quick add reads a title with.
@immutable
final class QuickAddSyntax {
  const new({
    required this.prefixes,
    this.languages = const {QuickAddLanguage.english},
    this.dateOrder = QuickAddDateOrder.monthFirst,
    this.calendarRepeats = true,
    this.durations = true,
  });

  /// Null while quick add magic is off.
  final QuickAddPrefixes? prefixes;
  final Set<QuickAddLanguage> languages;
  final QuickAddDateOrder dateOrder;

  /// Whether the server keeps every repeat by the calendar. Without, only
  /// those are read that [QuickAddRepeat] can say.
  final bool calendarRepeats;

  /// Whether `for 2h` is read, which needs a server that has durations.
  final bool durations;

  bool reads(QuickAddLanguage language) => languages.contains(language);

  @override
  bool operator ==(Object other) =>
      other is QuickAddSyntax &&
      other.prefixes == prefixes &&
      other.languages.length == languages.length &&
      other.languages.containsAll(languages) &&
      other.dateOrder == dateOrder &&
      other.calendarRepeats == calendarRepeats &&
      other.durations == durations;

  @override
  int get hashCode => Object.hash(
    prefixes,
    Object.hashAllUnordered(languages),
    dateOrder,
    calendarRepeats,
    durations,
  );
}
