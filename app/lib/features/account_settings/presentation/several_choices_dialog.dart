import 'package:material_ui/material_ui.dart';

/// Those of [options] the user ticks, at least one, starting from [chosen];
/// null when dismissed.
Future<Set<T>?> pickSeveral<T extends Object>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required Set<T> chosen,
}) => showDialog<Set<T>>(
  context: context,
  builder: (context) =>
      _SeveralChoicesDialog(title: title, options: options, chosen: chosen),
);

class _SeveralChoicesDialog<T extends Object> extends StatefulWidget {
  const new({
    required this.title,
    required this.options,
    required this.chosen,
    super.key,
  });

  final String title;
  final List<(T, String)> options;
  final Set<T> chosen;

  @override
  State<_SeveralChoicesDialog<T>> createState() =>
      _SeveralChoicesDialogState<T>();
}

class _SeveralChoicesDialogState<T extends Object>
    extends State<_SeveralChoicesDialog<T>> {
  late final Set<T> _chosen = {...widget.chosen};

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (value, label) in widget.options)
          CheckboxListTile(
            title: Text(label),
            value: _chosen.contains(value),
            onChanged: (_) => setState(() {
              if (!_chosen.remove(value)) _chosen.add(value);
            }),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      TextButton(
        onPressed: _chosen.isEmpty
            ? null
            : () => Navigator.of(context).pop(_chosen),
        child: Text(MaterialLocalizations.of(context).okButtonLabel),
      ),
    ],
  );
}
