import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/features/quick_add/application/local_quick_add_service.dart';
import 'package:vikunja_mobile/features/quick_add/application/quick_add_grammar.dart';
import 'package:vikunja_mobile/features/quick_add/application/quick_add_hints.dart';
import 'package:vikunja_mobile/features/quick_add/application/quick_add_plan.dart';

import '../../../helpers/label_user_fakes.dart';
import '../../../helpers/sample_data.dart';
import '../../../helpers/sync_fakes.dart';

/// Quick add on a server of this fork.
void main() {
  // A Wednesday.
  final now = DateTime(2027, 2, 10, 10, 30);
  final work = sampleProject(id: 1, title: 'Work');
  final garage = sampleProject(id: 2, title: 'Garage');
  late FakeTaskRepository tasks;

  setUp(() => tasks = FakeTaskRepository(FakeSyncEngine(clock: () => now)));

  LocalQuickAddService service({
    UserSettings settings = const UserSettings(),
    bool calendarRepeats = true,
  }) {
    final labels = FakeLabelRepository();
    return LocalQuickAddService(
      snapshot: QuickAddSnapshot(
        projects: [work, garage],
        labels: labels.labels,
        settings: settings,
      ),
      tasks: tasks,
      labels: labels,
      users: FakeUserRepository(),
      now: () => now,
      grammar: QuickAddGrammar.of(
        settings,
        fork: QuickAddSyntax(
          prefixes: quickAddPrefixes(
            settings.quickAddMagicMode,
            custom: settings.quickAddCustomPrefixes,
          ),
          languages: QuickAddLanguage.values.toSet(),
          dateOrder: QuickAddDateOrder.dayFirst,
          calendarRepeats: calendarRepeats,
        ),
      ),
    );
  }

  test('a line becomes a task with its calendar repeat and duration, and what '
      'an older client reads of them', () async {
    await service().submit('Post +Garage jeden Mo und Do um 9 Uhr für 30 min');

    final created = tasks.creates.single;
    expect(created.title, 'Post');
    expect(created.projectId, 2);
    expect(created.dueDate, DateTime(2027, 2, 11, 9).toUtc());
    expect(
      created.calendarRepeat,
      const CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 0x12),
    );
    expect(created.repeatAfter, const Duration(days: 1));
    expect(created.repeatMode, RepeatMode.afterAmount);
    expect(created.duration, const Duration(minutes: 30));
  });

  test('planned tasks follow each other, each for its own time, and a subtask '
      'has no plan', () async {
    final start = DateTime(2027, 2, 10, 9);
    await service().submit(
      'Post für 30 min\n  Buy stamps\nMilk',
      fallbackProjectId: 1,
      extras: QuickAddExtras(
        planned: (start: start, length: const Duration(hours: 1)),
      ),
    );

    expect(
      [
        for (final task in tasks.creates)
          (task.title, task.startDate, task.endDate),
      ],
      [
        ('Post', start.toUtc(), start.add(const Duration(minutes: 30)).toUtc()),
        ('Buy stamps', null, null),
        (
          'Milk',
          start.add(const Duration(minutes: 30)).toUtc(),
          start.add(const Duration(minutes: 90)).toUtc(),
        ),
      ],
    );
    expect(tasks.creates.map((task) => task.dueDate), everyElement(isNull));
  });

  test("the line's repeat and duration win over the sheet's, which fill in "
      'for a line without', () async {
    const extras = QuickAddExtras(
      repeatAfter: Duration(days: 365),
      calendarRepeat: CalendarRepeat(unit: CalendarRepeatUnit.year),
      duration: Duration(hours: 1),
    );
    await service().submit(
      'Post monatlich für 5 Minuten\nMilk',
      extras: extras,
    );

    final [line, plain] = tasks.creates;
    expect(line.calendarRepeat?.unit, CalendarRepeatUnit.month);
    expect(line.repeatMode, RepeatMode.monthly);
    expect(line.repeatAfter, Duration.zero);
    expect(line.duration, const Duration(minutes: 5));
    expect(plain.calendarRepeat, extras.calendarRepeat);
    expect(plain.repeatAfter, extras.repeatAfter);
    expect(plain.duration, extras.duration);
  });

  test('a repeat without a date starts today, on weekdays with the next one, '
      'on work days with those of the settings', () {
    // Saturday and Sunday.
    const weekend = UserSettings(workDays: 0x41);
    for (final (line, settings, due) in [
      ('Post jeden Tag', const UserSettings(), DateTime(2027, 2, 10, 12)),
      ('Post every mon and thu', const UserSettings(), DateTime(2027, 2, 11)),
      ('Post jeden Dienstag', const UserSettings(), DateTime(2027, 2, 16)),
      ('Post jeden Mittwoch', const UserSettings(), DateTime(2027, 2, 10)),
      ('Post werktags', const UserSettings(), DateTime(2027, 2, 10)),
      ('Post werktags', weekend, DateTime(2027, 2, 13)),
    ]) {
      final plan = service(settings: settings).plan(line);
      expect(plan.title, 'Post');
      expect(
        plan.dueDate,
        DateTime(due.year, due.month, due.day, 12).toUtc(),
        reason: line,
      );
      expect(plan.dueDateFromText, isFalse);
    }
  });

  test('a day or time given moves to the first weekday of the repeat', () {
    for (final (line, due) in [
      ('Sport jeden Montag um 18 Uhr', DateTime(2027, 2, 15, 18)),
      ('Sport jeden Mittwoch um 18 Uhr', DateTime(2027, 2, 10, 18)),
      ('Sport am 1.3. jeden Dienstag um 7:30', DateTime(2027, 3, 2, 7, 30)),
      ('Sport jede Woche um 18 Uhr', DateTime(2027, 2, 10, 18)),
    ]) {
      for (final calendarRepeats in [true, false]) {
        final plan = service(calendarRepeats: calendarRepeats).plan(line);
        expect(plan.title, 'Sport');
        expect(plan.dueDate, due.toUtc(), reason: line);
      }
    }
  });

  test('a server without calendar repeats gets a weekly one that starts on the '
      'day named', () async {
    await service(calendarRepeats: false)
        .submit('Müll jeden Montag', fallbackProjectId: 1);

    final created = tasks.creates.single;
    expect(created.title, 'Müll');
    expect(created.calendarRepeat, isNull);
    expect(created.repeatAfter, const Duration(days: 7));
    expect(created.repeatMode, RepeatMode.afterAmount);
    expect(created.dueDate, DateTime(2027, 2, 15, 12).toUtc());
  });

  test('a project not found keeps its token and every other part', () {
    final plan = service().plan('Post +Nowhere jeden Tag für 2h morgen');

    expect(plan.title, 'Post +Nowhere');
    expect(plan.unmatchedProject, 'Nowhere');
    expect(plan.calendarRepeat?.unit, CalendarRepeatUnit.day);
    expect(plan.duration, const Duration(hours: 2));
    expect(plan.parsed.durationPhrase, 'für 2h');
    expect(plan.dueDate, DateTime(2027, 2, 11, 12).toUtc());
  });

  test(
    'own prefixes, also for the project a subtask takes from its parent',
    () async {
      const settings = UserSettings(
        quickAddMagicMode: QuickAddMagicMode.custom,
        quickAddCustomPrefixes: (
          label: '#',
          project: '/',
          priority: '~',
          assignee: '%',
        ),
      );
      await service(
        settings: settings,
      ).submit('Tyres /Garage ~4 *now*\n  Valves', fallbackProjectId: work.id);

      final [tyres, valves] = tasks.creates;
      expect(tyres.title, 'Tyres *now*');
      expect(tyres.priority, TaskPriority.urgent);
      expect(tyres.projectId, garage.id);
      expect(valves.projectId, garage.id);
    },
  );

  test('hints name what stays: a German word only where German is not read, '
      'a time only where it is not', () {
    QuickAddHint? hint(String line, {bool englishOnly = false}) =>
        quickAddHint([service().plan(line)], englishOnly: englishOnly);

    expect(hint('Protokoll vom Montag'), isNull);
    expect(
      hint('Protokoll vom Montag', englishOnly: true),
      isA<ForeignDateWords>(),
    );
    expect(hint('Zahnarzt morgen 14:30'), isNull);
    expect(hint('Zahnarzt tomorrow um 14 Uhr'), isNull);
    expect(hint('Dentist tomorrow 14:30'), isA<TimeWithoutAt>());
    expect(hint('Passport every 11 years'), isA<RepeatTooLong>());
  });
}
