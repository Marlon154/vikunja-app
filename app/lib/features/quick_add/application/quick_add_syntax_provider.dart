import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/notifications/local_notification_gateway_provider.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/features/tasks/application/account_context_providers.dart';

part 'quick_add_syntax_provider.g.dart';

/// What the active account's quick add reads a title with, as the web app
/// of this fork's server does; null on a server without calendar repeats,
/// where upstream's grammar applies.
///
/// Until the user chooses languages on the web, those are English, the
/// app's and the account's: a phone in English still reads the German that
/// the web app reads for the account.
@riverpod
QuickAddSyntax? quickAddSyntax(Ref ref) {
  if (!ref.watch(activeServerHasProvider(Capability.calendarRepeats))) {
    return null;
  }
  final settings =
      ref.watch(userSettingsProvider).unwrapPrevious().value ??
      const UserSettings();
  final locale = ref
      .watch(deviceAppLocalizationsProvider)
      .localeName
      .split(RegExp('[_-]'));
  return QuickAddSyntax(
    prefixes: quickAddPrefixes(
      settings.quickAddMagicMode,
      custom: settings.quickAddCustomPrefixes,
    ),
    languages: QuickAddLanguage.resolve(
      settings.quickAddLanguages,
      interfaces: {
        locale.first,
        settings.language.split(RegExp('[_-]')).first.toLowerCase(),
      },
    ),
    dateOrder:
        QuickAddDateOrder.fromWire(settings.quickAddDateOrder) ??
        QuickAddDateOrder.of(
          language: locale.first,
          region: locale.skip(1).where((part) => part.length == 2).firstOrNull,
        ),
    durations: ref.watch(activeServerHasProvider(Capability.taskDuration)),
  );
}
