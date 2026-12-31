import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/theme/hex_color.dart';
import 'package:vikunja_mobile/app/theme/legible_color.dart';

/// A task's block on the hour grid: its title, its times where there is room
/// for them, and a stripe in the colour of its project. It fills what it is
/// given; a [ghost] shows where a held task would go.
class PlannerTile extends StatelessWidget {
  const new({
    required this.task,
    required this.times,
    required this.projectHexColor,
    this.faded = false,
    this.ghost = false,
    this.grip = false,
    super.key,
  });

  final Task task;
  final String times;
  final String? projectHexColor;

  /// While the task is held and its block shows elsewhere.
  final bool faded;
  final bool ghost;

  /// Marks the lower edge, which changes the length.
  final bool grip;

  static const double _padding = 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final done = task.done;
    final fill = done ? colors.surfaceContainerHigh : colors.primaryContainer;
    final text = done ? colors.onSurfaceVariant : colors.onPrimaryContainer;
    final stripe = switch (parseHexColor(projectHexColor ?? '')) {
      final color? => legibleOn(color, fill),
      null => done ? colors.outline : colors.primary,
    };
    final titleStyle = theme.textTheme.labelLarge!.copyWith(
      color: text,
      height: 1.2,
      decoration: done ? TextDecoration.lineThrough : null,
      decorationColor: text,
    );
    final timeStyle = theme.textTheme.labelSmall!.copyWith(
      color: text,
      height: 1.2,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(titleStyle.fontSize!) * titleStyle.height!;
    final timeLine = scaler.scale(timeStyle.fontSize!) * timeStyle.height!;
    return Opacity(
      opacity: faded ? 0.4 : 1,
      child: Padding(
        // The gap to the next block; the whole of it takes the finger.
        padding: const EdgeInsets.all(1),
        child: Material(
          color: fill,
          elevation: ghost ? 6 : 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            // The fill can be as light as the page (WCAG 1.4.11).
            side: BorderSide(color: done ? colors.outline : colors.primary),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: 4,
                child: ColoredBox(color: stripe),
              ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    4 + _padding,
                    _padding,
                    _padding,
                    0,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final room = constraints.maxHeight;
                      final showsTimes = room >= line + timeLine;
                      final lines =
                          ((room - (showsTimes ? timeLine : 0)) / line)
                              .floor()
                              .clamp(1, 20);
                      final title = Text(
                        task.title,
                        maxLines: lines,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      );
                      if (!showsTimes) return title;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(child: title),
                          Text(
                            times,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            style: timeStyle,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (grip)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: text.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: const SizedBox(width: 20, height: 3),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A task above the hour grid: due on the day, or planned for all of it.
class PlannerDayEntry extends StatelessWidget {
  const new({
    required this.task,
    required this.icon,
    this.time,
    this.urgent = false,
    super.key,
  });

  final Task task;
  final IconData icon;

  /// When it is due, unless that is the whole day.
  final String? time;

  /// The deadline has passed.
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = urgent ? colors.error : colors.onSurface;
    final time = this.time;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                time == null ? task.title : '$time ${task.title}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: color,
                  decoration: task.done ? TextDecoration.lineThrough : null,
                  decorationColor: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
