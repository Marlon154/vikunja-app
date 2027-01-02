import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/account_settings/presentation/several_choices_dialog.dart';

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

/// The work days picked, at least one, as the server reads none as
/// unchanged, starting from [days]; null when dismissed.
Future<int?> pickWorkDays(BuildContext context, int days) async {
  final l10n = context.l10n;
  final names = intl.DateFormat.EEEE(l10n.localeName);
  final picked = await pickSeveral<int>(
    context,
    title: l10n.forkSettingsWorkDays,
    options: [for (final bit in _daysInOrder) (bit, names.format(_dayOf(bit)))],
    chosen: {
      for (final bit in _daysInOrder)
        if (days & (1 << bit) != 0) bit,
    },
  );
  return picked?.fold<int>(0, (days, bit) => days | 1 << bit);
}
