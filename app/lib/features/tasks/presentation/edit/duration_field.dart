import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_formatting.dart';

/// How long a task takes: the usual lengths, and any other through a dialog.
/// Tapping the chosen one again removes it.
class DurationField extends StatelessWidget {
  const new({required this.value, required this.onChanged, super.key});

  static const choices = [
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 45),
    Duration(hours: 1),
    Duration(hours: 2),
  ];

  /// Zero for none.
  final Duration value;
  final ValueChanged<Duration> onChanged;

  Future<void> _pickOther(BuildContext context) async {
    final picked = await showDialog<Duration>(
      context: context,
      builder: (_) => _DurationDialog(value: value),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final choice in [
          ...choices,
          if (value > Duration.zero && !choices.contains(value)) value,
        ])
          ChoiceChip(
            label: Text(formatDuration(l10n, choice)),
            selected: choice == value,
            onSelected: (selected) =>
                onChanged(selected ? choice : Duration.zero),
          ),
        ActionChip(
          label: Text(l10n.forkDurationOther),
          onPressed: () => unawaited(_pickOther(context)),
        ),
      ],
    );
  }
}

class _DurationDialog extends StatefulWidget {
  const new({required this.value});

  final Duration value;

  @override
  State<_DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<_DurationDialog> {
  late final _hours = TextEditingController(text: _shown(widget.value.inHours));
  late final _minutes = TextEditingController(
    text: _shown(widget.value.inMinutes % 60),
  );

  static String _shown(int amount) => amount == 0 ? '' : '$amount';

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Duration get _entered => Duration(
    seconds: min(
      Task.maxRepeatAfter.inSeconds,
      Duration(
        hours: int.tryParse(_hours.text) ?? 0,
        minutes: int.tryParse(_minutes.text) ?? 0,
      ).inSeconds,
    ),
  );

  Widget _amount(
    TextEditingController controller,
    String label, {
    bool autofocus = false,
  }) => Expanded(
    child: TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.forkDuration),
      content: Row(
        children: [
          _amount(_hours, l10n.forkDurationHoursLabel, autofocus: true),
          const SizedBox(width: 16),
          _amount(_minutes, l10n.forkDurationMinutesLabel),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(material.cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _entered),
          child: Text(material.okButtonLabel),
        ),
      ],
    );
  }
}
