import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/picker_localizations.dart';
import 'package:vikunja_mobile/features/tasks/application/display_settings.dart';
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';
import 'package:vikunja_mobile/features/tasks/presentation/plan_text.dart';

import '../../helpers/pump_app.dart';

void main() {
  // A Thursday noon.
  final now = DateTime(2026, 10, 15, 12);
  late MaterialLocalizations materialEn;
  late MaterialLocalizations materialDe;

  setUpAll(() async {
    materialEn = await appMaterialLocalizationsDelegate.load(
      const Locale('en'),
    );
    materialDe = await appMaterialLocalizationsDelegate.load(
      const Locale('de'),
    );
  });

  String plan(
    DateTime start,
    DateTime end, {
    bool german = false,
    DisplaySettings settings = const DisplaySettings(),
    bool spoken = false,
    bool absolute = false,
  }) => formatPlan(
    german ? de : en,
    TaskPlan(start: start, end: end),
    now: now,
    formatter: MomentFormatter(
      l10n: german ? de : en,
      material: german ? materialDe : materialEn,
      settings: settings,
      alwaysUse24HourFormat: true,
    ),
    spoken: spoken,
    absolute: absolute,
  );
  DateTime oct(int day, [int hour = 0]) => DateTime(2026, 10, day, hour);

  test('names only what is needed to tell the day', () {
    expect(plan(oct(15, 9), oct(15, 10)), 'Planned 09:00');
    expect(plan(oct(16, 9), oct(16, 10)), 'Planned Fri 09:00');
    expect(plan(oct(22, 9), oct(22, 10)), 'Planned Oct 22 09:00');
    expect(plan(oct(16, 9), oct(16, 10), german: true), 'Geplant: Fr 09:00');
  });

  test('says no time for a day without one', () {
    expect(plan(oct(15), oct(16)), 'Planned today');
    expect(plan(oct(16), oct(17)), 'Planned Fri');
    expect(plan(oct(15), oct(16), german: true), 'Heute geplant');
  });

  test('says until when a plan of several days runs', () {
    expect(plan(oct(13), oct(17)), 'Planned until Fri');
    expect(plan(oct(13, 9), oct(16, 17)), 'Planned until Fri');
  });

  test('says that a plan was missed, never that it is overdue', () {
    expect(plan(oct(12, 9), oct(12, 10)), 'Planned Mon, not done');
    expect(plan(oct(1), oct(3)), 'Planned Oct 2, not done');
    expect(
      plan(oct(12, 9), oct(12, 10), german: true),
      'Geplant: Mo, nicht erledigt',
    );
  });

  test('uses the format picked on the web for a moment', () {
    expect(
      plan(
        oct(16, 9),
        oct(16, 10),
        settings: const DisplaySettings(
          dateDisplay: DateDisplay.yearMonthDayDashed,
        ),
      ),
      'Planned 2026-10-16 09:00',
    );
  });

  test('writes the day out for screen readers', () {
    expect(plan(oct(15, 9), oct(15, 10), spoken: true), 'Planned 09:00');
    expect(
      plan(oct(16, 9), oct(16, 10), spoken: true),
      'Planned Friday, October 16 09:00',
    );
  });

  test('says the date where the text is read later', () {
    expect(
      plan(oct(15, 9), oct(15, 10), absolute: true),
      'Planned Oct 15 09:00',
    );
    expect(plan(oct(15), oct(16), absolute: true), 'Planned Oct 15');
    expect(
      plan(oct(12, 9), oct(12, 10), absolute: true),
      'Planned Oct 12, not done',
    );
  });
}
