import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/notifications/local_notification_gateway_provider.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/features/quick_add/application/quick_add_syntax_provider.dart';
import 'package:vikunja_mobile/features/tasks/application/account_context_providers.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const german = QuickAddLanguage.german;
  const english = QuickAddLanguage.english;

  Future<QuickAddSyntax?> syntax({
    Set<Capability> server = const {
      Capability.calendarRepeats,
      Capability.taskDuration,
    },
    UserSettings settings = const UserSettings(),
    AppLocalizations? l10n,
  }) async {
    final container =
        ProviderContainer.test(
            overrides: [
              for (final capability in [
                Capability.calendarRepeats,
                Capability.taskDuration,
              ])
                activeServerHasProvider(capability)
                    .overrideWithValue(server.contains(capability)),
              userSettingsProvider.overrideWith(
                (ref) => Stream.value(settings),
              ),
              deviceAppLocalizationsProvider.overrideWithBuild(
                (ref, _) => l10n ?? en,
              ),
            ],
          )
          ..listen(userSettingsProvider, (_, _) {})
          ..listen(quickAddSyntaxProvider, (_, _) {});
    await container.pump();
    await container.read(userSettingsProvider.future);
    final read = container.read(quickAddSyntaxProvider);
    return read;
  }

  test("a server without calendar repeats has upstream's grammar for "
      'English', () async {
    expect(await syntax(server: const {}), isNull);
    expect(await syntax(server: const {Capability.taskDuration}), isNull);
    final repeats = await syntax(server: const {Capability.calendarRepeats});
    expect(repeats!.calendarRepeats, isTrue);
    expect(repeats.durations, isFalse);
    expect((await syntax())!.durations, isTrue);
  });

  test('German is read on every server', () async {
    final phone = await syntax(server: const {}, l10n: de);
    expect(phone!.languages, {english, german});
    expect(phone.calendarRepeats, isFalse);
    expect(phone.durations, isFalse);

    final chosen = await syntax(
      server: const {},
      settings: const UserSettings(quickAddLanguages: ['de']),
    );
    expect(chosen!.languages, {german});
  });

  test('so is the order of dates in numbers once it is chosen', () async {
    final chosen = await syntax(
      server: const {},
      settings: const UserSettings(quickAddDateOrder: 'dayFirst'),
    );
    expect(chosen!.languages, {english});
    expect(chosen.dateOrder, QuickAddDateOrder.dayFirst);
  });

  test(
    "until chosen, the languages are English, the app's and the account's",
    () async {
      expect((await syntax())!.languages, {english});
      expect((await syntax(l10n: de))!.languages, {english, german});
      expect(
        (await syntax(settings: const UserSettings(language: 'de-DE')))!
            .languages,
        {english, german},
      );
      expect(
        (await syntax(
          settings: const UserSettings(
            language: 'de-DE',
            quickAddLanguages: ['en'],
          ),
          l10n: de,
        ))!.languages,
        {english},
      );
    },
  );

  test("the date order is the app's until chosen", () async {
    expect((await syntax())!.dateOrder, QuickAddDateOrder.monthFirst);
    expect((await syntax(l10n: de))!.dateOrder, QuickAddDateOrder.dayFirst);
    expect(
      (await syntax(
        settings: const UserSettings(quickAddDateOrder: 'monthFirst'),
        l10n: de,
      ))!.dateOrder,
      QuickAddDateOrder.monthFirst,
    );
  });

  test('the prefixes follow the settings', () async {
    const own = (label: '#', project: '/', priority: '~', assignee: '%');
    expect(
      (await syntax(
        settings: const UserSettings(
          quickAddMagicMode: QuickAddMagicMode.custom,
          quickAddCustomPrefixes: own,
        ),
      ))!.prefixes,
      own,
    );
    expect(
      (await syntax(
        settings: const UserSettings(
          quickAddMagicMode: QuickAddMagicMode.disabled,
        ),
      ))!.prefixes,
      isNull,
    );
  });
}
