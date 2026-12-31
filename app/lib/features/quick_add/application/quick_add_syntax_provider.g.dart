// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quick_add_syntax_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What the active account's quick add reads a title with, as the web app
/// of this fork's server does; null on a server without calendar repeats,
/// where upstream's grammar applies.
///
/// Until the user chooses languages on the web, those are English, the
/// app's and the account's: a phone in English still reads the German that
/// the web app reads for the account.

@ProviderFor(quickAddSyntax)
final quickAddSyntaxProvider = QuickAddSyntaxProvider._();

/// What the active account's quick add reads a title with, as the web app
/// of this fork's server does; null on a server without calendar repeats,
/// where upstream's grammar applies.
///
/// Until the user chooses languages on the web, those are English, the
/// app's and the account's: a phone in English still reads the German that
/// the web app reads for the account.

final class QuickAddSyntaxProvider
    extends
        $FunctionalProvider<QuickAddSyntax?, QuickAddSyntax?, QuickAddSyntax?>
    with $Provider<QuickAddSyntax?> {
  /// What the active account's quick add reads a title with, as the web app
  /// of this fork's server does; null on a server without calendar repeats,
  /// where upstream's grammar applies.
  ///
  /// Until the user chooses languages on the web, those are English, the
  /// app's and the account's: a phone in English still reads the German that
  /// the web app reads for the account.
  QuickAddSyntaxProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'quickAddSyntaxProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$quickAddSyntaxHash();

  @$internal
  @override
  $ProviderElement<QuickAddSyntax?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  QuickAddSyntax? create(Ref ref) {
    return quickAddSyntax(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QuickAddSyntax? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QuickAddSyntax?>(value),
    );
  }
}

String _$quickAddSyntaxHash() => r'bd4c920fea45264b2f57a0015fd13edbdc80cae5';
