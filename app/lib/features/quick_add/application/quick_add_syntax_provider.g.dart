// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quick_add_syntax_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What the active account's quick add reads a title with, as the web app
/// of this fork's server does. Null where that is no more than upstream's
/// grammar reads: in English, on a server without calendar repeats.

@ProviderFor(quickAddSyntax)
final quickAddSyntaxProvider = QuickAddSyntaxProvider._();

/// What the active account's quick add reads a title with, as the web app
/// of this fork's server does. Null where that is no more than upstream's
/// grammar reads: in English, on a server without calendar repeats.

final class QuickAddSyntaxProvider
    extends
        $FunctionalProvider<QuickAddSyntax?, QuickAddSyntax?, QuickAddSyntax?>
    with $Provider<QuickAddSyntax?> {
  /// What the active account's quick add reads a title with, as the web app
  /// of this fork's server does. Null where that is no more than upstream's
  /// grammar reads: in English, on a server without calendar repeats.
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

String _$quickAddSyntaxHash() => r'cee44a8517f1144ee93c6e55733241d2b2ba7139';
