import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/theme/app_theme.dart';
import 'package:vikunja_mobile/features/quick_add/presentation/magic_spans.dart';
import 'package:vikunja_mobile/features/quick_add/presentation/magic_suggestions.dart';
import 'package:vikunja_mobile/features/quick_add/presentation/magic_text_controller.dart';
import 'package:vikunja_mobile/features/quick_add/presentation/quick_add_help_sheet.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/server_connections.dart';
import 'composer_harness.dart';

/// The new task sheet on a server of this fork, for an account that reads
/// German and English.
void main() {
  late ComposerHarness harness;

  setUp(() {
    harness = ComposerHarness()
      ..connection = forkServer()
      ..settings = const UserSettings(language: 'de-DE')
      ..syntax = QuickAddSyntax(
        prefixes: quickAddPrefixes(QuickAddMagicMode.vikunja),
        languages: QuickAddLanguage.values.toSet(),
        dateOrder: QuickAddDateOrder.dayFirst,
      );
  });

  List<(String, MagicSpanKind)> highlighted(WidgetTester tester) {
    final context = tester.element(composerField());
    final kinds = {
      for (final kind in MagicSpanKind.values)
        MagicColors.accentOf(context, kind): kind,
    };
    return [
      for (final child
          in composerController(tester)
                  .buildTextSpan(context: context, withComposing: false)
                  .children ??
              const <InlineSpan>[])
        if (child case TextSpan(:final text?, :final style?))
          if (kinds[style.color] case final kind?) (text, kind),
    ];
  }

  testWidgets('a German line shows its parts in colour and as chips, and a '
      'chip takes its part out of the text', (tester) async {
    await harness.open(tester);
    await typeLine(
      tester,
      'Post +Work jeden Mo und Do morgen um 9 Uhr für 30 min',
    );

    expect(highlighted(tester), [
      ('+Work', MagicSpanKind.project),
      ('jeden Mo und Do', MagicSpanKind.repeat),
      ('morgen um 9 Uhr', MagicSpanKind.date),
      ('für 30 min', MagicSpanKind.duration),
    ]);
    final repeat = find.widgetWithText(Chip, en.forkRepeatWeekOn('Mon, Thu'));
    final duration = find.widgetWithText(Chip, en.forkDurationMinutes(30));
    expect(repeat, findsOneWidget);
    expect(duration, findsOneWidget);
    expect(
      find.bySemanticsLabel(
        en.forkQuickAddDurationSemantics(en.forkDurationMinutes(30)),
      ),
      findsOneWidget,
    );

    for (final chip in [duration, repeat]) {
      await tester.ensureVisible(chip);
      await tester.tap(
        find.descendant(of: chip, matching: find.byIcon(Icons.close)),
      );
      await tester.pump();
    }
    expect(composerText(tester), 'Post +Work morgen um 9 Uhr');
    expect(duration, findsNothing);
  });

  testWidgets('a day that stays in the title is no part', (tester) async {
    await harness.open(tester);
    await typeLine(tester, 'Protokoll vom Montag schreiben morgen');

    expect(highlighted(tester), [('morgen', MagicSpanKind.date)]);

    await typeLine(tester, 'Protokoll vom Montag');
    expect(highlighted(tester), isEmpty);
    expect(inSheet(en.forkQuickAddHintGerman), findsNothing);
  });

  testWidgets('own prefixes mark and complete parts', (tester) async {
    const own = (label: '#', project: '/', priority: '~', assignee: '%');
    harness
      ..settings = const UserSettings(
        quickAddMagicMode: QuickAddMagicMode.custom,
        quickAddCustomPrefixes: own,
      )
      ..syntax = const QuickAddSyntax(prefixes: own);
    await harness.open(tester);
    await setComposerText(tester, 'Tyres #urgent /Garag');
    await tester.pumpAndSettle();

    expect(highlighted(tester).first, ('#urgent', MagicSpanKind.label));
    await tester.tap(
      find.descendant(
        of: find.byType(MagicSuggestions),
        matching: find.widgetWithText(ActionChip, 'Garage Sale'),
      ),
    );
    await tester.pumpAndSettle();
    expect(composerText(tester), 'Tyres #urgent /"Garage Sale" ');
    expect(highlighted(tester).last.$2, MagicSpanKind.project);
  });

  group('the help', () {
    Future<void> pumpHelp(
      WidgetTester tester, {
      Set<QuickAddLanguage> languages = const {QuickAddLanguage.english},
      QuickAddMagicMode mode = QuickAddMagicMode.vikunja,
      bool durations = true,
      bool calendarRepeats = true,
    }) async {
      usePhoneSurface(tester, logicalSize: const Size(360, 4000));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: appSupportedLocales,
          home: Scaffold(
            body: QuickAddHelpSheet(
              mode: mode,
              prefixes: quickAddPrefixes(mode)!,
              now: composerNow,
              syntax: QuickAddSyntax(
                prefixes: quickAddPrefixes(mode),
                languages: languages,
                calendarRepeats: calendarRepeats,
                durations: durations,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows the words of the languages that are read', (
      tester,
    ) async {
      await pumpHelp(tester, languages: QuickAddLanguage.values.toSet());
      expect(find.text(en.quickAddHelpEnglish), findsNothing);
      expect(find.text(en.forkQuickAddLanguages('both')), findsOneWidget);
      expect(find.text('tomorrow'), findsOneWidget);
      expect(find.text('übermorgen'), findsOneWidget);
      expect(find.text('every mon and thu'), findsOneWidget);
      expect(find.text('werktags'), findsOneWidget);
      expect(find.text('for 2h'), findsOneWidget);

      await pumpHelp(tester, languages: const {QuickAddLanguage.german});
      expect(find.text(en.forkQuickAddLanguages('de')), findsOneWidget);
      expect(find.text('tomorrow'), findsNothing);
      expect(find.text('übermorgen'), findsOneWidget);
      expect(find.text('for 2h'), findsNothing);

      await pumpHelp(tester, languages: const {});
      expect(find.text(en.forkQuickAddLanguages('none')), findsOneWidget);
      expect(find.text('übermorgen'), findsNothing);
      expect(find.text('27.11.'), findsOneWidget);
      expect(find.text(en.quickAddHelpRepeatsTitle), findsNothing);
      expect(find.text(en.forkDuration), findsNothing);
    });

    testWidgets('says where own prefixes come from, and nothing of durations '
        'the server does not have', (tester) async {
      await pumpHelp(tester, mode: QuickAddMagicMode.custom, durations: false);

      expect(find.text(en.forkQuickAddOwnPrefixes), findsOneWidget);
      expect(find.text(en.forkDuration), findsNothing);
    });

    testWidgets('on a server without calendar repeats names none of them', (
      tester,
    ) async {
      await pumpHelp(
        tester,
        languages: QuickAddLanguage.values.toSet(),
        calendarRepeats: false,
      );
      expect(find.text('jeden Montag'), findsOneWidget);
      expect(find.text('every 2 weeks'), findsOneWidget);
      expect(find.text('werktags'), findsNothing);
      expect(find.text('every mon and thu'), findsNothing);
    });

    test('names only what is read', () {
      ParsedTaskText parse(
        String example,
        QuickAddLanguage language, {
        bool calendarRepeats = true,
      }) => parseForkTaskText(
        'Task $example',
        now: composerNow,
        syntax: QuickAddSyntax(
          prefixes: quickAddPrefixes(QuickAddMagicMode.vikunja),
          languages: {language},
          calendarRepeats: calendarRepeats,
        ),
      );

      for (final (examples, language, read) in [
        (
          [...germanDateExamples(composerNow), ...germanTimeExamples],
          QuickAddLanguage.german,
          (ParsedTaskText parsed) => parsed.date,
        ),
        (
          [...germanRepeatExamples, ...germanCalendarRepeatExamples],
          QuickAddLanguage.german,
          (ParsedTaskText parsed) => parsed.calendarRepeat,
        ),
        (
          forkRepeatExamples,
          QuickAddLanguage.english,
          (ParsedTaskText parsed) => parsed.calendarRepeat,
        ),
        (
          germanDurationExamples,
          QuickAddLanguage.german,
          (ParsedTaskText parsed) => parsed.duration,
        ),
        (
          forkDurationExamples,
          QuickAddLanguage.english,
          (ParsedTaskText parsed) => parsed.duration,
        ),
      ]) {
        for (final example in examples) {
          final parsed = parse(example, language);
          expect(read(parsed), isNotNull, reason: example);
          expect(parsed.text, 'Task', reason: example);
        }
      }
      for (final example in germanRepeatExamples) {
        final parsed = parse(
          example,
          QuickAddLanguage.german,
          calendarRepeats: false,
        );
        expect(parsed.repeats, isNotNull, reason: example);
        expect(parsed.text, 'Task', reason: example);
      }
    });
  });
}
