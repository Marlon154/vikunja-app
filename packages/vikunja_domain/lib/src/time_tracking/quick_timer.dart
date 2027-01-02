import 'package:meta/meta.dart';

/// A timer the user starts often, from the fork's
/// `frontend_settings.quick_timers`.
@immutable
final class QuickTimer {
  const new(this.title, {this.projectId});

  final String title;

  /// Null for any project: the time goes where the timer is started.
  final int? projectId;

  @override
  bool operator ==(Object other) =>
      other is QuickTimer &&
      other.title == title &&
      other.projectId == projectId;

  @override
  int get hashCode => Object.hash(title, projectId);

  @override
  String toString() => 'QuickTimer($title, project: $projectId)';
}
