import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/tasks/application/calendar_repeat_editor.dart';

String _unitLabel(AppLocalizations l10n, CalendarRepeatUnit unit) =>
    switch (unit) {
      .second => l10n.forkRepeatUnitSeconds,
      .minute => l10n.forkRepeatUnitMinutes,
      .hour => l10n.repeatUnitHours,
      .day => l10n.repeatUnitDays,
      .week || .weekday => l10n.repeatUnitWeeks,
      .month => l10n.forkRepeatUnitMonths,
      .year => l10n.forkRepeatUnitYears,
    };

/// The repeat editor for a server with calendar repeats: never, or every so
/// many hours, days, weeks, months or years, weeks also on chosen days or on
/// the work days. [hasSubtasks] adds what happens to them.
class CalendarRepeatSection extends StatefulWidget {
  const new({
    required this.value,
    required this.onChanged,
    this.hasSubtasks = false,
    this.amountKey,
    super.key,
  });

  final CalendarRepeatSetting value;
  final bool hasSubtasks;

  /// The amount field's key, e.g. to bring its error into view.
  final Key? amountKey;

  /// Gets an updater over the latest setting, so edits in one frame add up.
  final void Function(
    CalendarRepeatSetting Function(CalendarRepeatSetting setting) change,
  )
  onChanged;

  @override
  State<CalendarRepeatSection> createState() => _CalendarRepeatSectionState();
}

class _CalendarRepeatSectionState extends State<CalendarRepeatSection> {
  late final _amount = TextEditingController(text: '${widget.value.amount}');

  @override
  void didUpdateWidget(CalendarRepeatSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An outside change rewrites the field; typing does not.
    final shown = int.tryParse(_amount.text) ?? 0;
    if (widget.value.amount != shown) {
      _amount.text = '${widget.value.amount}';
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = widget.value;
    final unit = value.unit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(l10n.repeatModeNone),
              selected: unit == null,
              onSelected: (_) =>
                  widget.onChanged((setting) => setting.withUnit(null)),
            ),
            for (final choice in [
              ...CalendarRepeatSetting.units,
              if (unit != null && !CalendarRepeatSetting.units.contains(unit))
                unit,
            ])
              ChoiceChip(
                label: Text(_unitLabel(l10n, choice)),
                selected: unit == choice,
                onSelected: (_) =>
                    widget.onChanged((setting) => setting.withUnit(choice)),
              ),
          ],
        ),
        if (unit != null) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: 112,
            child: TextField(
              key: widget.amountKey,
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: l10n.repeatAmountLabel,
                errorText: value.tooLong
                    ? l10n.repeatAmountTooLarge(
                        CalendarRepeat.maxInterval(unit),
                      )
                    : value.isValid
                    ? null
                    : l10n.repeatAmountInvalid,
                errorMaxLines: 5,
              ),
              onChanged: (text) => widget.onChanged(
                (setting) => setting.withAmount(int.tryParse(text) ?? 0),
              ),
            ),
          ),
          if (unit == CalendarRepeatUnit.week) ...[
            const SizedBox(height: 12),
            _WeekdayChips(value: value, onChanged: widget.onChanged),
          ],
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.repeatModeFromCompletion),
            value: value.fromCompletion,
            onChanged: (on) => widget.onChanged(
              (setting) => setting.withFromCompletion(on: on),
            ),
          ),
          if (widget.hasSubtasks || value.subtasks != RepeatSubtasks.byDefault)
            _SubtaskChoice(value: value, onChanged: widget.onChanged),
        ],
      ],
    );
  }
}

class _WeekdayChips extends StatelessWidget {
  const new({required this.value, required this.onChanged});

  final CalendarRepeatSetting value;
  final void Function(
    CalendarRepeatSetting Function(CalendarRepeatSetting setting) change,
  )
  onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final symbols = DateFormat.EEEE(l10n.localeName).dateSymbols;
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 7; i++)
              if ((first + i) % 7 case final day)
                FilterChip(
                  label: Text(
                    symbols.STANDALONESHORTWEEKDAYS[day],
                    semanticsLabel: symbols.STANDALONEWEEKDAYS[day],
                  ),
                  showCheckmark: false,
                  selected: value.isOn(day),
                  onSelected: (_) =>
                      onChanged((setting) => setting.withDayToggled(day)),
                ),
            FilterChip(
              label: Text(l10n.forkRepeatWorkdaysChip),
              showCheckmark: false,
              selected: value.onWorkDays,
              onSelected: (on) =>
                  onChanged((setting) => setting.withWorkDays(on: on)),
            ),
          ],
        ),
        if (switch (value.weekdays) {
              null => l10n.forkRepeatNoDayHint,
              0 => l10n.forkRepeatWorkdaysHint,
              _ => null,
            }
            case final hint?) ...[
          const SizedBox(height: 4),
          Text(
            hint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _SubtaskChoice extends StatelessWidget {
  const new({required this.value, required this.onChanged});

  final CalendarRepeatSetting value;
  final void Function(
    CalendarRepeatSetting Function(CalendarRepeatSetting setting) change,
  )
  onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.forkRepeatSubtasks, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final choice in RepeatSubtasks.values)
              // The server never goes back to the default.
              if (choice != RepeatSubtasks.byDefault ||
                  value.subtasks == RepeatSubtasks.byDefault)
                ChoiceChip(
                  label: Text(switch (choice) {
                    .byDefault => l10n.forkRepeatSubtasksDefault,
                    .reopen => l10n.forkRepeatSubtasksReopen,
                    .keep => l10n.forkRepeatSubtasksKeep,
                  }),
                  selected: choice == value.subtasks,
                  onSelected: (_) =>
                      onChanged((setting) => setting.withSubtasks(choice)),
                ),
          ],
        ),
      ],
    );
  }
}
