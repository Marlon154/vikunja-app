import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/features/quick_add/application/quick_add_lines.dart';

typedef TaskTextParser = ParsedTaskText Function(
  String text, {
  required DateTime now,
  required QuickAddMagicMode mode,
  ClockTime? defaultTime,
});

typedef ItemCleanup = String Function(
  String text,
  Iterable<String> items,
  String prefix,
);

typedef TaskRepeatOf = ({Duration repeatAfter, RepeatMode mode}) Function(
  QuickAddRepeat repeat,
);

/// The parts of `vikunja_logic` the quick-add service builds on, so that
/// tests can drive the service with a parser of their own.
final class QuickAddGrammar {
  const new({
    this.parse = parseTaskText,
    this.cleanup = _cleanupNames,
    this.prefixes = quickAddPrefixes,
    this.repeatOf = _taskRepeat,
    this.subtasks = parseSubtasksViaIndention,
  });

  /// The grammar for an account's [settings]: with [fork] the one of this
  /// fork's web app, else upstream's.
  factory of(UserSettings settings, {QuickAddSyntax? fork}) {
    final custom = settings.quickAddCustomPrefixes;
    return QuickAddGrammar(
      parse: fork == null
          ? (text, {required now, required mode, defaultTime}) => parseTaskText(
              text,
              now: now,
              mode: mode,
              custom: custom,
              defaultTime: defaultTime,
            )
          : (text, {required now, required mode, defaultTime}) =>
                parseForkTaskText(
                  text,
                  now: now,
                  syntax: fork,
                  defaultTime: defaultTime,
                ),
      prefixes: (mode) => quickAddPrefixes(mode, custom: custom),
      subtasks: subtaskParserWith(custom),
    );
  }

  final TaskTextParser parse;
  final ItemCleanup cleanup;
  final QuickAddPrefixes? Function(QuickAddMagicMode mode) prefixes;
  final TaskRepeatOf repeatOf;
  final SubtaskParser subtasks;
}

// The names are taken out after the dates, which can leave punctuation
// right behind one: `Call @bob tomorrow.` becomes `Call @bob.`.
String _cleanupNames(String text, Iterable<String> items, String prefix) =>
    cleanupItemText(text, items, prefix, beforePunctuation: true);

({Duration repeatAfter, RepeatMode mode}) _taskRepeat(QuickAddRepeat repeat) =>
    repeat.toTaskRepeat();
