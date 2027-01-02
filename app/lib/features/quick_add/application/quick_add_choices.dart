import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

/// The languages quick add reads for an account with these [settings]. Until
/// the user chooses them, those are English, the account's and the app's,
/// which is that of [localeName]: a phone in English still reads the German
/// that the web app reads for the account.
Set<QuickAddLanguage> quickAddLanguagesOf(
  UserSettings settings, {
  required String localeName,
}) => QuickAddLanguage.resolve(
  settings.quickAddLanguages,
  interfaces: {
    _parts(localeName).first,
    _parts(settings.language).first.toLowerCase(),
  },
);

/// How quick add reads `7/12` for an account with these [settings]; until
/// the user chooses, as people write it where [localeName] is used.
QuickAddDateOrder quickAddDateOrderOf(
  UserSettings settings, {
  required String localeName,
}) =>
    QuickAddDateOrder.fromWire(settings.quickAddDateOrder) ??
    QuickAddDateOrder.of(
      language: _parts(localeName).first,
      region: _parts(localeName)
          .skip(1)
          .where((part) => part.length == 2)
          .firstOrNull,
    );

List<String> _parts(String localeName) => localeName.split(RegExp('[_-]'));
