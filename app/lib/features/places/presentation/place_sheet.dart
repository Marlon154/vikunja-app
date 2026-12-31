import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/data_failure_card.dart';
import 'package:vikunja_mobile/features/common/presentation/loading_placeholder.dart';
import 'package:vikunja_mobile/features/places/presentation/open_in_maps.dart';
import 'package:vikunja_mobile/features/places/presentation/place_texts.dart';
import 'package:vikunja_mobile/features/tasks/presentation/pickers/picker_sheet.dart';

final _log = Logger('PlaceSheet');

/// Where a task's [place] is: its locations, each of which opens in the map
/// app of the device. From the places on the device, read again when it is
/// not among them; the place of someone else is a title only.
Future<void> showPlaceSheet(BuildContext context, TaskPlace place) =>
    showPickerSheet<void>(
      context,
      builder: (context, scrollController) =>
          PlaceSheet(place: place, scrollController: scrollController),
    );

class PlaceSheet extends ConsumerStatefulWidget {
  const new({required this.place, this.scrollController, super.key});

  final TaskPlace place;
  final ScrollController? scrollController;

  @override
  ConsumerState<PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends ConsumerState<PlaceSheet> {
  var _read = false;
  Object? _failure;
  var _mapFailed = false;

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      await ref.read(placeRepositoryProvider)?.refresh();
      if (mounted) setState(() => _read = true);
    } on Object catch (error) {
      _log.info('Reading the places failed: ${error.runtimeType}');
      if (mounted) setState(() => _failure = error);
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(Future(_load));
  }

  Future<void> _open(PlaceSpot spot, String title) async {
    final opened = await openSpotInMaps(ref, spot, title);
    if (mounted) setState(() => _mapFailed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final place = ref
        .watch(storedPlacesProvider)
        .value
        ?.where((place) => place.id == widget.place.id)
        .firstOrNull;
    final title = place?.title ?? widget.place.title;
    final failure = _failure;
    Widget note(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Semantics(liveRegion: true, child: Text(text)),
    );
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PickerHeader(title: title),
          if (_mapFailed) note(l10n.forkPlaceNoMapApp),
          if (place != null && place.spots.isEmpty)
            note(l10n.forkPlaceNoLocation)
          else if (place != null)
            for (final spot in place.spots)
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: Text(spotText(spot)),
                subtitle: Text(l10n.forkPlaceOpenMap),
                onTap: () => unawaited(_open(spot, title)),
              )
          else if (_read)
            note(l10n.forkPlaceTheirs)
          else if (failure != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DataFailureCard(
                error: failure,
                stale: false,
                onRetry: () => unawaited(_load()),
              ),
            )
          else
            LoadingPlaceholder(label: l10n.forkPlacesLoading),
        ],
      ),
    );
  }
}
