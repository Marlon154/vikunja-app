import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/theme/app_theme.dart';
import 'package:vikunja_mobile/features/tasks/application/calendar_repeat_editor.dart';
import 'package:vikunja_mobile/features/tasks/presentation/edit/calendar_repeat_section.dart';
import 'package:vikunja_mobile/features/tasks/presentation/edit/duration_field.dart';

import '../../helpers/pump_app.dart';

void main() {
  var setting = CalendarRepeatSetting.never;
  var duration = Duration.zero;

  Future<void> pumpSection(
    WidgetTester tester, {
    CalendarRepeatSetting value = CalendarRepeatSetting.never,
    Duration length = Duration.zero,
    bool hasSubtasks = false,
  }) async {
    setting = value;
    duration = length;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CalendarRepeatSection(
                  value: setting,
                  hasSubtasks: hasSubtasks,
                  onChanged: (change) =>
                      setState(() => setting = change(setting)),
                ),
                DurationField(
                  value: duration,
                  onChanged: (value) => setState(() => duration = value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('sets every two weeks on Monday and Friday', (tester) async {
    usePhoneSurface(tester);
    await pumpSection(tester);
    expect(find.byType(TextField), findsNothing);

    await tap(tester, en.repeatUnitWeeks);
    expect(find.text(en.forkRepeatNoDayHint), findsOneWidget);
    await tester.enterText(find.byType(TextField), '2');
    await tester.pumpAndSettle();
    await tap(tester, 'Mon');
    await tap(tester, 'Fri');

    expect(find.text(en.forkRepeatNoDayHint), findsNothing);
    expect(
      setting.rule,
      const CalendarRepeat(unit: .weekday, interval: 2, weekdays: 0x22),
    );

    await tap(tester, en.forkRepeatWorkdaysChip);
    expect(find.text(en.forkRepeatWorkdaysHint), findsOneWidget);
    expect(setting.rule, const CalendarRepeat(unit: .weekday, interval: 2));

    await tap(tester, en.repeatModeNone);
    expect(setting.rule, isNull);
    expect(find.text('Mon'), findsNothing);
  });

  testWidgets('counts from completion, and says how much is too much', (
    tester,
  ) async {
    usePhoneSurface(tester);
    await pumpSection(tester);

    await tap(tester, en.forkRepeatUnitMonths);
    await tap(tester, en.repeatModeFromCompletion);
    expect(
      setting.rule,
      const CalendarRepeat(unit: .month, fromCompletion: true),
    );

    await tester.enterText(find.byType(TextField), '122');
    await tester.pumpAndSettle();
    expect(find.text(en.repeatAmountTooLarge(121)), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text(en.repeatAmountInvalid), findsOneWidget);
  });

  testWidgets('a unit from elsewhere has its chip while it is chosen', (
    tester,
  ) async {
    await pumpSection(
      tester,
      value: const CalendarRepeatSetting(unit: .minute, amount: 5),
    );
    expect(find.text(en.forkRepeatUnitMinutes), findsOneWidget);
    expect(find.text(en.forkRepeatUnitSeconds), findsNothing);
  });

  testWidgets('asks about the subtasks only where there are some, and has '
      'no way back to the settings', (tester) async {
    usePhoneSurface(tester);
    await pumpSection(tester, value: const CalendarRepeatSetting(unit: .day));
    expect(find.text(en.forkRepeatSubtasks), findsNothing);

    await pumpSection(
      tester,
      value: const CalendarRepeatSetting(unit: .day),
      hasSubtasks: true,
    );
    expect(find.text(en.forkRepeatSubtasksDefault), findsOneWidget);
    await tap(tester, en.forkRepeatSubtasksKeep);
    expect(setting.rule, const CalendarRepeat(unit: .day, subtasks: .keep));
    expect(find.text(en.forkRepeatSubtasksDefault), findsNothing);
  });

  testWidgets('a length is a tap, another one a dialog', (tester) async {
    usePhoneSurface(tester);
    await pumpSection(tester);

    await tap(tester, '45 min');
    expect(duration, const Duration(minutes: 45));
    await tap(tester, '45 min');
    expect(duration, Duration.zero);

    await tap(tester, en.forkDurationOther);
    await tester.enterText(
      find.widgetWithText(TextField, en.forkDurationHoursLabel),
      '3',
    );
    await tester.enterText(
      find.widgetWithText(TextField, en.forkDurationMinutesLabel),
      '20',
    );
    await tap(tester, 'OK');
    expect(duration, const Duration(hours: 3, minutes: 20));
    expect(find.text('3 h 20 min'), findsOneWidget);

    await tap(tester, en.forkDurationOther);
    await tap(tester, 'Cancel');
    expect(duration, const Duration(hours: 3, minutes: 20));
  });

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets('fits a 320 dp phone in ${locale.languageCode} at 200 % with '
        "named targets of a finger's size", (tester) async {
      final semantics = tester.ensureSemantics();
      usePhoneSurface(tester, logicalSize: const Size(320, 1800));
      useLocale(tester, locale);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpSection(
        tester,
        value: const CalendarRepeatSetting(unit: .week, weekdays: 0),
        length: const Duration(hours: 7, minutes: 10),
        hasSubtasks: true,
      );

      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tap(tester, lookupAppLocalizations(locale).forkDurationOther);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }
}
