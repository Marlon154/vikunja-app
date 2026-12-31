import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/db/mappers/task_mappers.dart';
import 'package:vikunja_mobile/core/outbox/apply_task_changes.dart';

import '../../helpers/sample_data.dart';

void main() {
  test('a cover change survives every rewrite of queued changes', () {
    const changes = TaskChanges(
      title: 'Ship',
      description: '<p>a</p>',
      descriptionBase: '',
      labels: IdSetChange(added: {1}),
      coverImageAttachmentId: 0,
    );
    for (final rewritten in [
      changesAfterCreate(changes),
      withoutLabels(changes, {1}),
      withoutPlacements(changes),
      withoutRelatedTasks(changes, {9}),
      withDescriptionBase(changes, '<p>web</p>'),
      withoutDescription(changes),
    ]) {
      expect(rewritten.coverImageAttachmentId, 0);
    }
  });

  test('a cover the task no longer has leaves the change, and nothing else '
      'does', () {
    final changes = TaskChanges(
      title: 'Ship',
      description: '<p>a</p>',
      descriptionBase: '',
      done: true,
      dueDate: DateChange.set(DateTime.utc(2026, 11, 24)),
      labels: const IdSetChange(added: {1}),
      relations: RelationChange(
        added: {const TaskRelationRef(TaskRelationKind.related, 9)},
      ),
      kanban: const {3: BucketPlacement(bucketId: 4, position: 1)},
      positions: const {5: 2.5},
      coverImageAttachmentId: 7,
      doneBase: const DoneBase(),
    );

    expect(
      withoutCover(changes),
      TaskChanges(
        title: 'Ship',
        description: '<p>a</p>',
        descriptionBase: '',
        done: true,
        dueDate: DateChange.set(DateTime.utc(2026, 11, 24)),
        labels: const IdSetChange(added: {1}),
        relations: RelationChange(
          added: {const TaskRelationRef(TaskRelationKind.related, 9)},
        ),
        kanban: const {3: BucketPlacement(bucketId: 4, position: 1)},
        positions: const {5: 2.5},
        doneBase: const DoneBase(),
      ),
    );
  });

  group('dates set here are in whole seconds, as the server keeps them', () {
    final fine = DateTime.utc(2026, 11, 23, 14, 23, 45, 678, 912);
    final whole = DateTime.utc(2026, 11, 23, 14, 23, 45);

    test('in a create', () {
      final task = applyChangesToNewTask(
        const NewTask(projectId: 1, title: 'Call Bob'),
        TaskChanges(
          dueDate: DateChange.set(fine),
          startDate: DateChange.set(fine.toLocal()),
        ),
      );

      expect(task.dueDate, whole);
      expect(task.startDate, whole);
    });

    test('in the reminders, absolute and relative', () {
      final reminders = withLocalInstants(
        [
          TaskReminder(reminder: fine),
          const TaskReminder(
            relativePeriod: Duration(minutes: -15),
            relativeTo: ReminderRelativeTo.dueDate,
          ),
        ],
        dueDate: fine,
        startDate: null,
        endDate: null,
      );

      expect(reminders.map((reminder) => reminder.reminder), [
        whole,
        whole.subtract(const Duration(minutes: 15)),
      ]);
    });
  });

  group('an exact repeat rule', () {
    const rule = CalendarRepeat(unit: .weekday, weekdays: 0x2a);
    final change = TaskChanges(
      repeatAfter: rule.approximateAfter,
      repeatMode: rule.approximateMode,
      calendarRepeat: rule,
      duration: const Duration(hours: 1),
    );
    final daily = sampleTask(
      id: 1,
      title: 'Gym',
      repeatAfter: const Duration(days: 1),
    ).copyWith(calendarRepeat: const CalendarRepeat(unit: .day));

    test('shows on the row, and goes with the next simple repeat', () {
      final now = DateTime.utc(2026, 12, 31);
      final ruled = applyTaskChanges(taskRow(daily), change, now: now);
      expect(taskFromRow(ruled).calendarRepeat, rule);
      expect(taskFromRow(ruled).duration, const Duration(hours: 1));

      final renamed = applyTaskChanges(
        ruled,
        const TaskChanges(title: 'Swim'),
        now: now,
      );
      expect(taskFromRow(renamed).calendarRepeat, rule);
      expect(taskFromRow(renamed).duration, const Duration(hours: 1));

      final removed = applyTaskChanges(
        ruled,
        const TaskChanges(
          repeatAfter: Duration.zero,
          repeatMode: RepeatMode.afterAmount,
          duration: Duration.zero,
        ),
        now: now,
      );
      expect(removed.calendarRepeat, isNull);
      expect(removed.duration, isNull);
    });

    test('folds into a create', () {
      final task = applyChangesToNewTask(
        const NewTask(projectId: 1, title: 'Gym'),
        change,
      );
      expect(task.calendarRepeat, rule);
      expect(task.duration, const Duration(hours: 1));
      expect(
        applyChangesToNewTask(
          task,
          const TaskChanges(title: 'b'),
        ).calendarRepeat,
        rule,
      );
    });

    test('goes ahead of a Done as a whole, the duration with the Done', () {
      final withDone = change.merge(const TaskChanges(done: true));

      expect(
        scheduleOf(withDone),
        TaskChanges(
          repeatAfter: rule.approximateAfter,
          repeatMode: rule.approximateMode,
          calendarRepeat: rule,
        ),
      );
      expect(
        withoutSentSchedule(withDone, base: null),
        const TaskChanges(done: true, duration: Duration(hours: 1)),
      );
    });

    test('is on the server or not at all, though both rules approximate to '
        'the same', () {
      // "Every day" is all an older client sees of either.
      expect(rule.approximateAfter, daily.repeatAfter);
      final unmatched = unmatchedBody(
        change,
        daily,
        coverImageAttachmentId: null,
      );
      expect(unmatched, change);

      final landed = daily.copyWith(
        calendarRepeat: const CalendarRepeat(
          unit: .weekday,
          weekdays: 0x2a,
          subtasks: .keep,
        ),
        duration: const Duration(hours: 1),
      );
      expect(
        unmatchedBody(change, landed, coverImageAttachmentId: null).isEmpty,
        isTrue,
        reason: 'a rule without a choice for the subtasks keeps theirs',
      );
      expect(
        unmatchedBody(
          change,
          sampleTask(
            id: 1,
            title: 'Gym',
            repeatAfter: const Duration(days: 1),
          ).copyWith(duration: const Duration(hours: 1)),
          coverImageAttachmentId: null,
        ).isEmpty,
        isTrue,
        reason: 'another server got only the approximation',
      );
    });

    test('kept back, it applies only while the repeat is still the one it '
        'replaced', () {
      final base = heldBaseOf(change, daily, coverImageAttachmentId: null);

      expect(
        stillApplicable(change, base, daily, coverImageAttachmentId: null),
        change,
      );
      expect(
        stillApplicable(
          change,
          base,
          daily.copyWith(calendarRepeat: const CalendarRepeat(unit: .year)),
          coverImageAttachmentId: null,
        ),
        const TaskChanges(duration: Duration(hours: 1)),
      );
    });
  });
}
