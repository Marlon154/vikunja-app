import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/tasks/application/repeat_editor.dart';
import 'package:vikunja_mobile/features/tasks/presentation/edit/locked_repeat_section.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

void main() {
  final task =
      sampleTask(
        id: 1,
        title: 'Gym',
        repeatAfter: const Duration(days: 1),
      ).copyWith(
        calendarRepeat: const CalendarRepeat(unit: .weekday, weekdays: 0x2a),
      );

  test('locks only a rule the repeat editor cannot express', () {
    expect(LockedRepeatSection.locks(task), isTrue);
    expect(LockedRepeatSection.locks(sampleTask(id: 1, title: 'a')), isFalse);
    expect(
      LockedRepeatSection.locks(
        task.copyWith(calendarRepeat: const CalendarRepeat(unit: .week)),
      ),
      isFalse,
    );
  });

  testWidgets('shows the rule, removes it and takes the removal back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    usePhoneSurface(tester, logicalSize: const Size(320, 740));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final opened = RepeatSetting.fromTask(task);
    var value = opened;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: appSupportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                LockedRepeatSection(
                  task: task,
                  value: value,
                  onChanged: (repeat) => setState(() => value = repeat),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // The locale's week starts on Sunday, which this rule leaves out.
    expect(find.text('Every week on Mon, Wed, Fri'), findsOneWidget);
    expect(find.text(en.forkRepeatLockedHint), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    await tester.tap(find.text(en.forkRepeatRemove));
    await tester.pumpAndSettle();
    expect(value.mode, RepeatEditorMode.none);
    expect(find.text('Every week on Mon, Wed, Fri'), findsNothing);
    expect(find.text(en.forkRepeatRemovedHint), findsOneWidget);

    await tester.tap(find.text(en.forkRepeatKeep));
    await tester.pumpAndSettle();
    expect(value, opened);
    expect(find.text('Every week on Mon, Wed, Fri'), findsOneWidget);
    semantics.dispose();
  });
}
