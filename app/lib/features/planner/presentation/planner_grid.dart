import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';

/// How tall the hours are.
@immutable
final class PlannerMetrics {
  const new(this.hourHeight);

  /// A step of the planner is as tall as a finger needs, within limits: a
  /// day of quarters would not end, one of hours would be hard to read.
  factory of(PlannerSettings settings) => PlannerMetrics(
    (kMinInteractiveDimension * 60 / settings.slot.inMinutes).clamp(64, 96),
  );

  final double hourHeight;

  /// The column of the hours.
  static const double gutter = 48;

  /// Room for the upper half of the first hour's label.
  static const double _above = 8;

  double get height => _above + 24 * hourHeight;

  double topOf(num minute) =>
      (_above + minute / 60 * hourHeight).clamp(0, height);

  double heightFor(num minutes) => minutes / 60 * hourHeight;

  double minutesFor(double height) => height / hourHeight * 60;

  double minuteAt(double y) => minutesFor(y - _above);

  /// The least time a block takes the room of, so that it can be tapped.
  int get leastMinutes => minutesFor(kMinInteractiveDimension).ceil();

  @override
  bool operator ==(Object other) =>
      other is PlannerMetrics && other.hourHeight == hourHeight;

  @override
  int get hashCode => hourHeight.hashCode;
}

/// A block of a day, from [top] to [bottom] in minutes.
@immutable
final class PlannerGridSlot {
  const new({
    required this.key,
    required this.top,
    required this.bottom,
    required this.column,
    required this.columns,
    required this.child,
  });

  final Key key;
  final int top;
  final int bottom;
  final int column;
  final int columns;
  final Widget child;
}

/// A day of the grid. `now` draws the line of the current time; a tap on
/// empty time reports the minute of the step it is in.
typedef PlannerGridDay = ({
  String label,
  bool works,
  DateTime? now,
  List<PlannerGridSlot> slots,
  ValueChanged<int>? onTapTime,
});

/// The hours of the [days] side by side, those outside the working hours
/// shaded.
class PlannerGrid extends StatelessWidget {
  const new({
    required this.daysKey,
    required this.metrics,
    required this.settings,
    required this.days,
    required this.hourLabel,
    super.key,
  });

  /// On the days without the column of the hours.
  final GlobalKey daysKey;
  final PlannerMetrics metrics;
  final PlannerSettings settings;
  final List<PlannerGridDay> days;
  final String Function(int hour) hourLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      height: metrics.height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: PlannerMetrics.gutter,
            // The blocks say their times.
            child: ExcludeSemantics(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Stack(
                  children: [
                    for (var hour = 1; hour < 24; hour++)
                      PositionedDirectional(
                        top: metrics.topOf(hour * 60) - 8,
                        start: 0,
                        end: 4,
                        child: Text(
                          hourLabel(hour),
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.fade,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              key: daysKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final day in days)
                  Expanded(
                    child: _DayColumn(
                      day: day,
                      metrics: metrics,
                      settings: settings,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const new({required this.day, required this.metrics, required this.settings});

  final PlannerGridDay day;
  final PlannerMetrics metrics;
  final PlannerSettings settings;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (:label, :works, :now, :slots, :onTapTime) = day;
    final step = settings.slot.inMinutes;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                // The button for a new task is beside the grid.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: onTapTime == null
                      ? null
                      : (details) => onTapTime(
                          (metrics.minuteAt(details.localPosition.dy) / step)
                                  .floor()
                                  .clamp(0, 24 * 60 ~/ step - 1) *
                              step,
                        ),
                  child: CustomPaint(
                    painter: _HoursPainter(
                      metrics: metrics,
                      from: works
                          ? settings.dayStart.hour * 60 +
                                settings.dayStart.minute
                          : 24 * 60,
                      until: works
                          ? settings.dayEnd.hour * 60 + settings.dayEnd.minute
                          : 24 * 60,
                      line: colors.outlineVariant,
                      shade: colors.surfaceContainer,
                    ),
                  ),
                ),
              ),
            ),
            for (final slot in slots)
              PositionedDirectional(
                key: slot.key,
                top: metrics.topOf(slot.top),
                height: metrics.heightFor(slot.bottom - slot.top),
                start: constraints.maxWidth / slot.columns * slot.column,
                width: constraints.maxWidth / slot.columns,
                child: slot.child,
              ),
            if (now != null)
              PositionedDirectional(
                top: metrics.topOf(now.hour * 60 + now.minute) - 3,
                start: 0,
                end: 0,
                height: 6,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.error,
                            shape: BoxShape.circle,
                          ),
                          child: const SizedBox.square(dimension: 6),
                        ),
                        Expanded(
                          child: ColoredBox(
                            color: colors.error,
                            child: const SizedBox(height: 2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The lines of the hours, over the shade of those nobody works in.
class _HoursPainter extends CustomPainter {
  const new({
    required this.metrics,
    required this.from,
    required this.until,
    required this.line,
    required this.shade,
  });

  final PlannerMetrics metrics;
  final int from;
  final int until;
  final Color line;
  final Color shade;

  @override
  void paint(Canvas canvas, Size size) {
    final shadePaint = Paint()..color = shade;
    canvas
      ..drawRect(
        Rect.fromLTRB(0, metrics.topOf(0), size.width, metrics.topOf(from)),
        shadePaint,
      )
      ..drawRect(
        Rect.fromLTRB(0, metrics.topOf(until), size.width, size.height),
        shadePaint,
      );
    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var hour = 0; hour < 24; hour++) {
      final y = metrics.topOf(hour * 60);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    canvas.drawLine(Offset.zero, Offset(0, size.height), linePaint);
  }

  @override
  bool shouldRepaint(_HoursPainter oldDelegate) =>
      oldDelegate.metrics != metrics ||
      oldDelegate.from != from ||
      oldDelegate.until != until ||
      oldDelegate.line != line ||
      oldDelegate.shade != shade;
}

/// The weekday and the number of each day above its column. The columns say
/// their days to screen readers.
class PlannerDayHeads extends StatelessWidget {
  const new({required this.days, required this.today, super.key});

  final List<DateTime> days;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final locale = context.l10n.localeName;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ExcludeSemantics(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: Row(
          children: [
            const SizedBox(width: PlannerMetrics.gutter),
            for (final day in days)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${intl.DateFormat.E(locale).format(day)} '
                    '${intl.DateFormat.d(locale).format(day)}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: day == today
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
