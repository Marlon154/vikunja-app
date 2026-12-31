// The parts of a pattern follow each other without a space.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'package:vikunja_logic/src/quick_add/amounts.dart';
import 'package:vikunja_logic/src/quick_add/fork/quick_add_syntax.dart';
import 'package:vikunja_logic/src/quick_add/fork/title_phrase.dart';

typedef FoundDuration = ({String text, Duration? duration, String? phrase});

const _number = '[0-9]{1,4}(?:[.,][0-9]{1,2})?';

final RegExp _english = phrasePattern(
  'for (?:'
  '(?<oneAndHalf>an hour and a half)'
  '|(?<half>half an hour)'
  '|(?<one>an? (?<oneUnit>hour|minute))'
  // `for 5 m` may be metres, `for 45m` is not.
  '|(?<minutes>$_number)(?:m|(?: ?(?:mins?|minutes?)))'
  '|(?<minuteWord>$amountWordsPattern) (?:mins?|minutes?)'
  '|(?:(?<hours>$_number) ?(?:h|hrs?|hours?)|(?<hourWord>$amountWordsPattern)'
  ' (?:hrs?|hours?))'
  '(?: ?(?:and )?(?<rest>[0-9]{1,2})(?: ?(?:m|mins?|minutes?)|(?![0-9 .,])))?'
  ')',
);

const _germanHalves = {
  'eineinhalb': 1.5,
  'anderthalb': 1.5,
  'zweieinhalb': 2.5,
  'dreieinhalb': 3.5,
  'viereinhalb': 4.5,
};

const _germanUnits = r'(?<hourUnit>h|std\.?|stunden?)|(?:min\.?|minuten?)';

String _germanAmount(String end) =>
    '(?:(?<one>eine) (?<oneUnit>stunde|minute)'
    '|(?<half>eine(?:r)? halben?) stunde'
    '|(?<threeQuarters>eine dreiviertelstunde)'
    '|(?<quarter>eine viertelstunde)'
    '|(?<halves>${anyOf(_germanHalves.keys)}) stunden?'
    '|(?<word>${anyOf(germanAmounts.keys)}) (?<wordUnit>stunden|minuten)'
    '|(?<amount>$_number) ?(?:$_germanUnits)'
    r'(?: ?(?:und )?(?<rest>[0-9]{1,2})(?: ?(?:m|min\.?|minuten?)'
    '|(?![0-9 .,])))?)$end';

final RegExp _germanFor = phrasePattern('(?:für|fuer) ${_germanAmount('')}');
final RegExp _germanLong = phrasePattern(_germanAmount(' lang'));

/// German number words, as far as people write them out.
const germanAmounts = {
  'ein': 1, 'eine': 1, 'einen': 1, 'einem': 1, 'einer': 1, //
  'zwei': 2, 'drei': 3, 'vier': 4, 'fünf': 5, 'fuenf': 5, 'sechs': 6,
  'sieben': 7, 'acht': 8, 'neun': 9, 'zehn': 10, 'elf': 11, 'zwölf': 12,
  'zwoelf': 12,
};

/// The first duration of [text], `for 2h` or `für 45 Minuten`, which needs
/// its word and a unit so that plain numbers stay in a title.
FoundDuration parseDuration(String text, Set<QuickAddLanguage> languages) {
  for (final (pattern, durationOf) in [
    if (languages.contains(QuickAddLanguage.german)) ...[
      (_germanFor, _germanDuration),
      (_germanLong, _germanDuration),
    ],
    if (languages.contains(QuickAddLanguage.english))
      (_english, _englishDuration),
  ]) {
    for (final match in pattern.allMatches(text)) {
      final minutes = durationOf(match);
      if (minutes == null || minutes <= 0) continue;
      return (
        text: withoutPhrase(text, match.start, match.end),
        duration: Duration(minutes: minutes.round()),
        phrase: match[0],
      );
    }
  }
  return (text: text, duration: null, phrase: null);
}

double _amount(String text) => double.parse(text.replaceFirst(',', '.'));

num? _englishDuration(RegExpMatch match) {
  if (match.namedGroup('oneAndHalf') != null) return 90;
  if (match.namedGroup('half') != null) return 30;
  if (match.namedGroup('one') != null) {
    return match.namedGroup('oneUnit')!.toLowerCase() == 'hour' ? 60 : 1;
  }
  if (match.namedGroup('minutes') case final minutes?) return _amount(minutes);
  if (match.namedGroup('minuteWord') case final word?) {
    return parseQuickAddAmount(word);
  }
  final hours = switch (match.namedGroup('hours')) {
    final hours? => _amount(hours),
    null => parseQuickAddAmount(match.namedGroup('hourWord')!)!,
  };
  return hours * 60 + _rest(match);
}

num? _germanDuration(RegExpMatch match) {
  if (match.namedGroup('one') != null) {
    return match.namedGroup('oneUnit')!.toLowerCase() == 'stunde' ? 60 : 1;
  }
  if (match.namedGroup('half') != null) return 30;
  if (match.namedGroup('threeQuarters') != null) return 45;
  if (match.namedGroup('quarter') != null) return 15;
  if (match.namedGroup('halves') case final halves?) {
    return _germanHalves[halves.toLowerCase()]! * 60;
  }
  if (match.namedGroup('word') case final word?) {
    final amount = germanAmounts[word.toLowerCase()]!;
    final hours = match.namedGroup('wordUnit')!.toLowerCase() == 'stunden';
    return hours ? amount * 60 : amount;
  }
  final amount = _amount(match.namedGroup('amount')!);
  if (match.namedGroup('hourUnit') == null) {
    return match.namedGroup('rest') == null ? amount : null;
  }
  return amount * 60 + _rest(match);
}

int _rest(RegExpMatch match) => switch (match.namedGroup('rest')) {
  final rest? => int.parse(rest),
  null => 0,
};
