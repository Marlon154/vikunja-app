import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/layout/readable_app_bar.dart';
import 'package:vikunja_mobile/app/layout/readable_width.dart';
import 'package:vikunja_mobile/core/repositories/place_repository.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/app_bar_text_action.dart';
import 'package:vikunja_mobile/features/common/presentation/centered_scroll_view.dart';
import 'package:vikunja_mobile/features/common/presentation/data_failure_card.dart';
import 'package:vikunja_mobile/features/common/presentation/discard_changes_dialog.dart';
import 'package:vikunja_mobile/features/common/presentation/empty_state.dart';
import 'package:vikunja_mobile/features/common/presentation/form_parts.dart';
import 'package:vikunja_mobile/features/common/presentation/loading_placeholder.dart';
import 'package:vikunja_mobile/features/common/presentation/option_sheet.dart';
import 'package:vikunja_mobile/features/common/presentation/screen_title.dart';
import 'package:vikunja_mobile/features/common/presentation/section_card.dart';
import 'package:vikunja_mobile/features/places/presentation/open_in_maps.dart';
import 'package:vikunja_mobile/features/places/presentation/place_texts.dart';
import 'package:vikunja_mobile/features/places/presentation/spot_picker.dart';
import 'package:vikunja_mobile/features/sync/application/offline_state.dart';
import 'package:vikunja_mobile/features/sync/presentation/offline_notice.dart';

final _log = Logger('PlaceForm');

/// Metres.
const _radii = [50, 100, 200, 500, 1000, 2000, 5000];

/// One location in the form, with what is typed for its address.
final class _Spot {
  new(this.spot) : address = TextEditingController(text: spot.address);

  PlaceSpot spot;
  final TextEditingController address;

  PlaceSpot get edited => spot.copyWith(address: address.text.trim());
}

/// A new place ([placeId] null) or one of the user's own: its name and the
/// locations it stands for, each with its address and how far around it
/// counts. Saving waits for the server, which takes the whole place, and
/// stays open with the reason when it refuses.
class PlaceFormPage extends ConsumerStatefulWidget {
  const new({this.placeId, super.key});

  final int? placeId;

  @override
  ConsumerState<PlaceFormPage> createState() => _PlaceFormPageState();
}

class _PlaceFormPageState extends ConsumerState<PlaceFormPage> {
  final _title = TextEditingController();
  final _spots = <_Spot>[];
  Place? _original;
  var _saving = false;
  var _closing = false;
  var _titleTouched = false;
  String? _error;

  /// Of the read of the places for the one to edit.
  Object? _loadFailure;

  bool get _creating => widget.placeId == null;

  @override
  void initState() {
    super.initState();
    if (!_creating) unawaited(Future(_loadMissing));
  }

  /// The page may open before the places were ever read here.
  Future<void> _loadMissing() async {
    if (!mounted || _original != null) return;
    setState(() => _loadFailure = null);
    try {
      final stored = await ref.read(storedPlacesProvider.future);
      if (!mounted || stored != null) return;
      await ref.read(placeRepositoryProvider)?.refresh();
    } on Object catch (error) {
      _log.info('Reading the places failed: ${error.runtimeType}');
      if (mounted) setState(() => _loadFailure = error);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    for (final spot in _spots) {
      spot.address.dispose();
    }
    super.dispose();
  }

  void _adopt(Place place) {
    if (_original != null) return;
    _original = place;
    _title.text = place.title;
    _spots.addAll([for (final spot in place.spots) _Spot(spot)]);
  }

  bool get _dirty {
    final original = _original;
    if (original == null) {
      return _title.text.trim().isNotEmpty || _spots.isNotEmpty;
    }
    return Place(
          id: original.id,
          title: _title.text.trim(),
          spots: [for (final spot in _spots) spot.edited],
        ) !=
        Place(
          id: original.id,
          title: original.title.trim(),
          spots: [
            for (final spot in original.spots)
              spot.copyWith(address: spot.address.trim()),
          ],
        );
  }

  bool get _canSave =>
      !_saving && isPlaceTitle(_title.text) && (_creating || _dirty);

  Future<void> _save() async {
    final repository = ref.read(placeRepositoryProvider);
    if (repository == null || !_canSave) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final spots = [for (final spot in _spots) spot.edited];
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      switch (widget.placeId) {
        case null:
          await repository.create(_title.text, spots);
        case final id:
          await repository.update(id, _title.text, spots);
      }
    } on Object catch (error) {
      _log.warning('Saving a place failed: ${error.runtimeType}');
      unawaited(HapticFeedback.heavyImpact());
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = placeFailureText(l10n, error);
      });
      return;
    }
    if (!mounted) return;
    setState(() => _closing = true);
    router.pop();
    unawaited(HapticFeedback.selectionClick());
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.forkPlaceSaved)));
  }

  Future<void> _leaveIfConfirmed() async {
    final router = GoRouter.of(context);
    final discard = await confirmDiscardChanges(
      context,
      body: context.l10n.forkPlaceDiscard,
    );
    if (discard && mounted) {
      setState(() => _closing = true);
      router.pop();
    }
  }

  Future<void> _add() async {
    final spot = await pickSpot(context);
    if (spot == null || !mounted) return;
    setState(() => _spots.add(_Spot(spot)));
  }

  void _remove(_Spot spot) {
    setState(() => _spots.remove(spot));
    // Its field is still in the tree until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => spot.address.dispose());
  }

  Future<void> _pickRadius(_Spot spot) async {
    final l10n = context.l10n;
    final radius = await showOptionSheet<int>(
      context,
      title: l10n.forkPlaceRadiusTitle,
      options: [
        for (final radius in {..._radii, spot.spot.radius}.toList()..sort())
          SheetOption(
            value: radius,
            label: radiusText(l10n, radius),
            selected: radius == spot.spot.radius,
          ),
      ],
    );
    if (radius == null || !mounted) return;
    setState(() => spot.spot = spot.spot.copyWith(radius: radius));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stored = _creating ? null : ref.watch(storedPlacesProvider);
    final place = stored?.value
        ?.where((place) => place.id == widget.placeId)
        .firstOrNull;
    if (place != null) _adopt(place);

    final Widget body;
    if (_creating || _original != null) {
      body = _form();
    } else if (stored?.value != null) {
      body = CenteredScrollView(
        maxWidth: ReadableWidth.form,
        child: EmptyState(
          icon: Icons.location_off_outlined,
          title: l10n.forkPlaceEdit,
          body: l10n.forkPlaceGone,
        ),
      );
    } else if (_loadFailure case final failure?) {
      body = CenteredScrollView(
        maxWidth: ReadableWidth.form,
        child: DataFailureCard(
          error: failure,
          stale: false,
          onRetry: () => unawaited(_loadMissing()),
        ),
      );
    } else {
      body = CenteredScrollView(
        maxWidth: ReadableWidth.form,
        child: LoadingPlaceholder(label: l10n.forkPlacesLoading),
      );
    }

    return PopScope(
      canPop: _closing || (!_dirty && !_saving),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) unawaited(_leaveIfConfirmed());
      },
      child: Scaffold(
        appBar: ReadableAppBar(
          maxWidth: ReadableWidth.form,
          title: ScreenTitle(
            _creating ? l10n.forkPlaceNew : l10n.forkPlaceEdit,
          ),
          actions: [
            AppBarTextAction(
              onPressed: _canSave ? () => unawaited(_save()) : null,
              child: Text(_saving ? l10n.forkPlaceSaving : l10n.forkPlaceSave),
            ),
            const SizedBox(width: 8),
          ],
          bottom: _saving
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(4),
                  child: LinearProgressIndicator(),
                )
              : null,
        ),
        body: body,
      ),
    );
  }

  Widget _form() {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final offline = ref.watch(offlineProvider) != null;
    final error = _error;
    return ReadableWidth.builder(
      maxWidth: ReadableWidth.form,
      builder: (_, _, inset) => ListView(
        padding: EdgeInsets.fromLTRB(inset, 8, inset, 32),
        children: [
          if (offline)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: OfflineNotice(),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _title,
              enabled: !_saving,
              autofocus: _creating,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [CodePointLimitFormatter(Place.maxTitleLength)],
              decoration: InputDecoration(
                labelText: l10n.forkPlaceName,
                errorText: _titleTouched && _title.text.trim().isEmpty
                    ? l10n.forkPlaceNameRequired
                    : null,
              ),
              onChanged: (_) => setState(() => _titleTouched = true),
            ),
          ),
          if (error != null) FormErrorText(error),
          FormSectionTitle(l10n.forkPlaceLocations),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              l10n.forkPlaceLocationsHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SectionCard(
            children: [
              for (final spot in _spots)
                _SpotFields(
                  key: ObjectKey(spot),
                  spot: spot,
                  enabled: !_saving,
                  onChanged: () => setState(() {}),
                  onPickRadius: () => unawaited(_pickRadius(spot)),
                  onOpenMap: () => unawaited(
                    openSpotInMapsOrSay(context, ref, spot.spot, _title.text),
                  ),
                  onRemove: () => _remove(spot),
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l10n.forkPlaceAddLocation),
                enabled: !_saving && _spots.length < Place.maxSpots,
                onTap: () => unawaited(_add()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpotFields extends StatelessWidget {
  const new({
    required this.spot,
    required this.enabled,
    required this.onChanged,
    required this.onPickRadius,
    required this.onOpenMap,
    required this.onRemove,
    super.key,
  });

  final _Spot spot;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onPickRadius;
  final VoidCallback onOpenMap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextField(
              controller: spot.address,
              enabled: enabled,
              // Wraps, but Return ends the edit instead of adding a line.
              maxLines: null,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                CodePointLimitFormatter(PlaceSpot.maxAddressLength),
              ],
              decoration: InputDecoration(
                labelText: l10n.forkPlaceLocationName,
                helperText: coordinatesText(spot.spot),
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: enabled ? onPickRadius : null,
                icon: const Icon(Icons.radar),
                label: Text(radiusText(l10n, spot.spot.radius)),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: onOpenMap,
                    tooltip: l10n.forkPlaceOpenMap,
                    icon: const Icon(Icons.map_outlined),
                  ),
                  IconButton(
                    onPressed: enabled ? onRemove : null,
                    tooltip: l10n.forkPlaceRemoveLocation,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
