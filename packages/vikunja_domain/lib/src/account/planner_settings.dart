import 'package:meta/meta.dart';
import 'package:vikunja_domain/src/account/user_settings.dart';

/// The fork's `frontend_settings.planner`, with its defaults for what was
/// never set. The rest of it, the shape of the web's week among them, is
/// not held here.
@immutable
final class PlannerSettings {
  const new({
    this.dayStart = const ClockTime(8, 0),
    this.dayEnd = const ClockTime(18, 0),
    this.slot = const Duration(minutes: 30),
    this.defaultDuration = const Duration(hours: 1),
    this.showDone = false,
  });

  /// The working hours. The end is after the start.
  final ClockTime dayStart;
  final ClockTime dayEnd;

  /// The step in which a time is picked.
  final Duration slot;

  /// How long a task without a duration is planned for.
  final Duration defaultDuration;

  /// Done tasks stay in the day.
  final bool showDone;

  @override
  bool operator ==(Object other) =>
      other is PlannerSettings &&
      other.dayStart == dayStart &&
      other.dayEnd == dayEnd &&
      other.slot == slot &&
      other.defaultDuration == defaultDuration &&
      other.showDone == showDone;

  @override
  int get hashCode =>
      Object.hash(dayStart, dayEnd, slot, defaultDuration, showDone);

  @override
  String toString() =>
      'PlannerSettings(${dayStart.wireName}-${dayEnd.wireName}, '
      'slot: ${slot.inMinutes} min, '
      'defaultDuration: ${defaultDuration.inMinutes} min, '
      'showDone: $showDone)';
}
