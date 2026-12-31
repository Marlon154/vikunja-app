import 'package:vikunja_logic/src/quick_add/phrase_ends.dart';

/// Where a phrase of the fork's grammar starts, as a regular expression to
/// put before one made with `unicode: true`: at the line's start or after
/// a space.
const phraseStart = r'(?<!\S)';

/// Where it ends: never in the middle of a word, also not of one joined
/// with a hyphen (`heute-show`).
const phraseEnd = "(?!$quickAddWordCharacter|['\u2019-]$quickAddWordCharacter)";

/// [pattern] between [phraseStart] and [phraseEnd], in any case.
RegExp phrasePattern(String pattern, {String end = phraseEnd}) =>
    RegExp('$phraseStart(?:$pattern)$end', caseSensitive: false, unicode: true);

/// [names] as alternatives, the longest first, so that `mon` never hides
/// `monday`.
String anyOf(Iterable<String> names) =>
    (names.toList()..sort((a, b) => b.length.compareTo(a.length))).join('|');

final _leadingPunctuation = RegExp(r'^[.,;:!?)\u2013-]+(?:\s+|$)');
final _trailingPunctuation = RegExp(r'(?:\s*[,;:]|\s+[\u2013-])+$');
final _startsPunctuated = RegExp(r'^[.,;:!?\u2026)\]}]');

/// [text] without what stands from [start] to [end], and without the
/// punctuation that only belonged to it: `7.12.: Paket` is `Paket`, and
/// `Paket, 7.12., Post` is `Paket, Post`.
String withoutPhrase(String text, int start, int end) {
  var before = text.substring(0, start).trimRight();
  var after = text.substring(end).trimLeft();
  if (before.trimLeft().isEmpty) {
    after = after.replaceFirst(_leadingPunctuation, '');
  }
  if (after.isEmpty) before = before.replaceFirst(_trailingPunctuation, '');
  if (before.endsWith(',') && after.startsWith(',')) {
    after = after.substring(1).trimLeft();
  }
  if (before.isEmpty || after.isEmpty) return '$before$after';
  return _startsPunctuated.hasMatch(after) ? '$before$after' : '$before $after';
}

/// The word right before [start], in lower case; empty at the line's start
/// and after punctuation, which ends what it said.
String wordBefore(String text, int start) =>
    _lastWord
        .stringMatch(text.substring(0, start).trimRight())
        ?.toLowerCase() ??
    '';

final _lastWord = RegExp(r'\S+$');
