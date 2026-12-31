import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_mobile/features/overview/application/due_date_groups.dart';

import '../../helpers/sample_data.dart';

void main() {
  // A Saturday noon, local time.
  final now = DateTime(2026, 10, 10, 12);

  test('splits tasks into the overview sections by local calendar day', () {
    final sections = groupTasksByDate([
      sampleTask(id: 1, title: 'later', due: now.add(const Duration(days: 8))),
      sampleTask(id: 2, title: 'none'),
      sampleTask(
        id: 3,
        title: 'overdue',
        due: now.subtract(const Duration(minutes: 1)),
      ),
      sampleTask(id: 4, title: 'tonight', due: DateTime(2026, 10, 10, 23, 59)),
      sampleTask(id: 5, title: 'week', due: DateTime(2026, 10, 17, 23, 59)),
      sampleTask(id: 6, title: 'yesterday', due: DateTime(2026, 10, 9, 23, 59)),
      sampleTask(id: 7, title: 'tomorrow', due: DateTime(2026, 10, 11)),
      sampleTask(
        id: 8,
        title: 'done late',
        due: DateTime(2026, 10, 9),
        done: true,
      ),
    ], now);

    expect(
      {
        for (final section in sections)
          section.group: section.tasks.map((t) => t.title).toList(),
      },
      {
        DueGroup.overdue: ['overdue', 'yesterday', 'done late'],
        DueGroup.today: ['tonight'],
        DueGroup.nextSevenDays: ['week', 'tomorrow'],
        DueGroup.later: ['later'],
        DueGroup.noDate: ['none'],
      },
    );
  });

  test('a task marked done here stays overdue while its Undo is offered, '
      'though it was due earlier today', () {
    final dueThisMorning = sampleTask(
      id: 1,
      title: 'this morning',
      due: DateTime(2026, 10, 10, 9),
    );

    for (final task in [dueThisMorning, dueThisMorning.copyWith(done: true)]) {
      expect(
        groupTasksByDate([task], now).single.group,
        DueGroup.overdue,
        reason: 'done: ${task.done}',
      );
    }
  });

  test('leaves out empty sections and keeps the section order', () {
    final sections = groupTasksByDate([
      sampleTask(id: 1, title: 'a'),
      sampleTask(id: 2, title: 'b', due: now.add(const Duration(hours: 1))),
    ], now);

    expect(sections.map((s) => s.group), [DueGroup.today, DueGroup.noDate]);
  });

  test('a due date just after midnight counts as that day', () {
    final sections = groupTasksByDate([
      sampleTask(id: 1, title: 'a', due: DateTime(2026, 10, 18, 0, 0, 1)),
    ], now);

    expect(sections.single.group, DueGroup.later);
  });

  test('nothing to group gives no sections', () {
    expect(groupTasksByDate(const [], now), isEmpty);
  });

  test('in the order of the dates that list them, where asked', () {
    final tasks = [
      sampleTask(id: 1, title: 'due', due: DateTime(2026, 10, 10, 18)),
      sampleTask(id: 2, title: 'planned', start: DateTime(2026, 10, 10, 14)),
      sampleTask(id: 3, title: 'missed', start: DateTime(2026, 10, 8, 14)),
    ];
    List<int> ids({required bool byDate}) => [
      for (final task in groupTasksByDate(
        tasks,
        now,
        byDate: byDate,
      ).single.tasks)
        task.id,
    ];

    expect(ids(byDate: true), [3, 2, 1]);
    expect(ids(byDate: false), [1, 2, 3]);
  });
}
