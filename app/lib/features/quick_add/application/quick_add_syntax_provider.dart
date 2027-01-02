import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/notifications/local_notification_gateway_provider.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/features/quick_add/application/quick_add_choices.dart';
import 'package:vikunja_mobile/features/tasks/application/account_context_providers.dart';

part 'quick_add_syntax_provider.g.dart';

/// What the active account's quick add reads a title with, as the web app
/// of this fork's server does. Null where that is no more than upstream's
/// grammar reads: in English, on a server without calendar repeats.
@riverpod
QuickAddSyntax? quickAddSyntax(Ref ref) {
  final calendarRepeats = ref.watch(
    activeServerHasProvider(Capability.calendarRepeats),
  );
  final settings =
      ref.watch(userSettingsProvider).unwrapPrevious().value ??
      const UserSettings();
  final localeName = ref.watch(deviceAppLocalizationsProvider).localeName;
  final languages = quickAddLanguagesOf(settings, localeName: localeName);
  if (!calendarRepeats &&
      languages.singleOrNull == QuickAddLanguage.english &&
      settings.quickAddDateOrder == null) {
    return null;
  }
  return QuickAddSyntax(
    prefixes: quickAddPrefixes(
      settings.quickAddMagicMode,
      custom: settings.quickAddCustomPrefixes,
    ),
    languages: languages,
    dateOrder: quickAddDateOrderOf(settings, localeName: localeName),
    calendarRepeats: calendarRepeats,
    durations: ref.watch(activeServerHasProvider(Capability.taskDuration)),
  );
}
