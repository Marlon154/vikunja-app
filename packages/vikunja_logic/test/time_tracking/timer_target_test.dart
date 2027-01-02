import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

TimerTarget _on(String comment, {int? projectId}) =>
    (taskId: null, projectId: projectId, comment: comment);

void main() {
  group('quick timers', () {
    const timers = [
      QuickTimer('Mail'),
      QuickTimer('Support', projectId: 4),
      QuickTimer('Gone', projectId: 9),
      QuickTimer('Mail', projectId: 4),
      QuickTimer('Support', projectId: 4),
    ];

    test('without a project, all but those of a project that is not there', () {
      expect(quickTimerTargets(timers, projectIds: {1, 4}), [
        _on('Mail'),
        _on('Support', projectId: 4),
        _on('Mail', projectId: 4),
        _on('Support', projectId: 4),
      ]);
    });

    test('in a project its own come first, each title once, and all book on '
        'it', () {
      expect(quickTimerTargets(timers, projectIds: {1, 4}, projectId: 4), [
        _on('Support', projectId: 4),
        _on('Mail', projectId: 4),
      ]);
      expect(quickTimerTargets(timers, projectIds: {1, 4}, projectId: 1), [
        _on('Mail', projectId: 1),
      ]);
    });
  });

  group('the running timer', () {
    final start = DateTime.utc(2027, 1, 2, 9);

    test('is on a target with its project and its comment', () {
      final running = TimeEntry(
        id: 1,
        start: start,
        projectId: 4,
        comment: 'Mail',
      );
      expect(isTimerOn(running, _on('Mail', projectId: 4)), isTrue);
      expect(isTimerOn(running, _on('Mail')), isFalse);
      expect(isTimerOn(running, _on('Support', projectId: 4)), isFalse);
      expect(isTimerOn(null, _on('Mail')), isFalse);
    });

    test('is on its task whatever its comment says', () {
      final running = TimeEntry(id: 1, start: start, taskId: 7, comment: 'x');
      expect(isTimerOn(running, timerOnTask(7)), isTrue);
      expect(isTimerOn(running, timerOnTask(8)), isFalse);
      expect(isTimerOn(running, _on('x')), isFalse);
    });
  });
}
