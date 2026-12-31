import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';

// A Sunday, the first bit of a set of days.
DateTime _dayOf(int bit) => DateTime(2023, 1, 1 + bit);

/// Monday first, as a work week is read.
const _daysInOrder = [1, 2, 3, 4, 5, 6, 0];

/// The days in [days], a bit per day with Sunday the lowest, by their short
/// names.
String workDaysLabel(AppLocalizations l10n, int days) {
  final names = intl.DateFormat.E(l10n.localeName);
  return [
    for (final bit in _daysInOrder)
      if (days & (1 << bit) != 0) names.format(_dayOf(bit)),
  ].join(', ');
}

/// The work days picked, at least one, starting from [days]; null when
/// dismissed.
Future<int?> pickWorkDays(BuildContext context, int days) => showDialog<int>(
  context: context,
  builder: (context) => WorkDaysDialog(days: days),
);

class WorkDaysDialog extends StatefulWidget {
  const new({required this.days, super.key});

  final int days;

  @override
  State<WorkDaysDialog> createState() => _WorkDaysDialogState();
}

class _WorkDaysDialogState extends State<WorkDaysDialog> {
  late int _days = widget.days;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final names = intl.DateFormat.EEEE(l10n.localeName);
    return AlertDialog(
      title: Text(l10n.forkSettingsWorkDays),
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final bit in _daysInOrder)
            CheckboxListTile(
              title: Text(names.format(_dayOf(bit))),
              value: _days & (1 << bit) != 0,
              onChanged: (_) => setState(() => _days ^= 1 << bit),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          // The server reads no day as unchanged.
          onPressed: _days == 0 ? null : () => Navigator.of(context).pop(_days),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
