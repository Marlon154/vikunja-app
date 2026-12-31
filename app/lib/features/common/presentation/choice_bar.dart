import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';

/// One of a few [choices], side by side in the control of the platform. The
/// screen reader hears [label] before them.
class ChoiceBar<T extends Object> extends StatelessWidget {
  const new({
    required this.label,
    required this.choices,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;

  /// The names of the values, in order.
  final Map<T, String> choices;
  final T selected;

  /// Not called for the value already selected.
  final ValueChanged<T> onSelected;

  void _pick(T value) {
    if (value != selected) onSelected(value);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: switch (Theme.of(context).platform) {
      TargetPlatform.iOS ||
      TargetPlatform.macOS => CupertinoSlidingSegmentedControl<T>(
        groupValue: selected,
        onValueChanged: (value) {
          if (value != null) _pick(value);
        },
        children: {
          for (final MapEntry(key: value, value: name) in choices.entries)
            value: Text(name, textAlign: TextAlign.center),
        },
      ),
      _ => SegmentedButton<T>(
        segments: [
          for (final MapEntry(key: value, value: name) in choices.entries)
            ButtonSegment(
              value: value,
              label: Text(name, textAlign: TextAlign.center),
            ),
        ],
        selected: {selected},
        expandedInsets: EdgeInsets.zero,
        onSelectionChanged: (selected) => _pick(selected.single),
      ),
    },
  );
}
