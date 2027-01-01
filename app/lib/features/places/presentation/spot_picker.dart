import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/platform/app_settings_page.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/form_parts.dart';
import 'package:vikunja_mobile/features/places/presentation/place_texts.dart';
import 'package:vikunja_mobile/features/places/presentation/position_failure_text.dart';
import 'package:vikunja_mobile/features/tasks/application/account_context_providers.dart';
import 'package:vikunja_mobile/features/tasks/presentation/pickers/picker_sheet.dart';

final _log = Logger('SpotPicker');

/// The server's limits for the text of a search, in characters.
const _minQueryLength = 3;
const _maxQueryLength = 200;

/// Lets the user name a location: by the device's position, by coordinates
/// or a link of a map, or by its address on a server that searches those.
/// A search is sent only when the user asks for it, as the server passes it
/// on. Null when dismissed.
Future<PlaceSpot?> pickSpot(BuildContext context) => showPickerSheet<PlaceSpot>(
  context,
  heightFactor: 0.9,
  builder: (context, scrollController) =>
      SpotPicker(scrollController: scrollController),
);

class SpotPicker extends ConsumerStatefulWidget {
  const new({this.scrollController, super.key});

  final ScrollController? scrollController;

  @override
  ConsumerState<SpotPicker> createState() => _SpotPickerState();
}

class _SpotPickerState extends ConsumerState<SpotPicker> {
  final _query = TextEditingController();
  List<PlaceMatch>? _matches;
  var _searching = false;
  var _locating = false;

  /// Too inexact to be taken without the user's word.
  DevicePosition? _inexact;
  String? _error;

  /// Counts the searches: an answer to an earlier text comes too late.
  var _searches = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _close(PlaceSpot spot) => closeSheet(ModalRoute.of(context), spot);

  /// An inexact position gets a radius that takes the user in.
  void _closeAt(DevicePosition position) {
    final (:point, :accuracy) = position;
    _close(
      PlaceSpot(
        latitude: point.latitude,
        longitude: point.longitude,
        radius: isInexact(accuracy)
            ? math.min((accuracy / 100).ceil() * 100, PlaceSpot.maxRadius)
            : PlaceSpot.defaultRadius,
      ),
    );
  }

  Future<void> _usePosition(PositionSource source) async {
    if (_locating) return;
    final l10n = context.l10n;
    setState(() {
      _locating = true;
      _inexact = null;
      _error = null;
    });
    try {
      final position = await source.current();
      if (!mounted) return;
      if (isInexact(position.accuracy)) {
        setState(() => _inexact = position);
      } else {
        _closeAt(position);
      }
    } on PositionFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = positionFailureText(l10n, failure.problem));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _edited() {
    _searches++;
    setState(() {
      _matches = null;
      _searching = false;
      _error = null;
    });
  }

  Future<void> _search() async {
    final repository = ref.read(placeRepositoryProvider);
    final query = _query.text.trim();
    if (repository == null || !_searchable) return;
    final l10n = context.l10n;
    final search = ++_searches;
    setState(() {
      _searching = true;
      _matches = null;
      _error = null;
    });
    try {
      final matches = await repository.search(query);
      if (!mounted || search != _searches) return;
      setState(() {
        _searching = false;
        _matches = matches;
      });
    } on Object catch (error) {
      _log.warning('Searching an address failed: ${error.runtimeType}');
      if (!mounted || search != _searches) return;
      setState(() {
        _searching = false;
        _error = placeSearchFailureText(l10n, error);
      });
    }
  }

  void _submit({required bool searches}) {
    if (parseCoordinates(_query.text) case final point?) {
      _close(PlaceSpot(latitude: point.latitude, longitude: point.longitude));
    } else if (searches) {
      unawaited(_search());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final searches = ref.watch(activeServerHasProvider(.placeSearch));
    final source = ref.watch(positionSourceProvider);
    final point = parseCoordinates(_query.text);
    final typed = point == null
        ? null
        : PlaceSpot(latitude: point.latitude, longitude: point.longitude);
    final matches = _matches;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerHeader(title: l10n.forkPlaceAddLocation),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              if (source != null)
                ListTile(
                  leading: _locating
                      ? SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            semanticsLabel: l10n.forkNearbyLooking,
                          ),
                        )
                      : const Icon(Icons.my_location),
                  title: Text(l10n.forkPlaceUsePosition),
                  enabled: !_locating,
                  onTap: () => unawaited(_usePosition(source)),
                ),
              if (_inexact case final position?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          l10n.forkPositionInexact(
                            distanceText(l10n, position.accuracy),
                          ),
                        ),
                      ),
                      OverflowBar(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => _closeAt(position),
                            child: Text(l10n.forkPositionUseAnyway),
                          ),
                          TextButton(
                            onPressed: () => unawaited(
                              ref.read(appSettingsPageProvider).open(),
                            ),
                            child: Text(l10n.forkPositionSettings),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _query,
                  autocorrect: false,
                  textInputAction: searches && point == null
                      ? TextInputAction.search
                      : TextInputAction.done,
                  // A link of a map is longer than any address.
                  inputFormatters: [CodePointLimitFormatter(2000)],
                  decoration: InputDecoration(
                    labelText: searches
                        ? l10n.forkPlaceFind
                        : l10n.forkPlaceFindCoordinates,
                    helperText: searches
                        ? l10n.forkPlaceSearchNote
                        : l10n.forkPlaceFindHelp,
                    helperMaxLines: 3,
                    suffixIcon: searches && point == null
                        ? IconButton(
                            tooltip: l10n.forkPlaceSearch,
                            icon: const Icon(Icons.search),
                            onPressed: _searchable
                                ? () => unawaited(_search())
                                : null,
                          )
                        : null,
                  ),
                  onChanged: (_) => _edited(),
                  onSubmitted: (_) => _submit(searches: searches),
                ),
              ),
              if (typed != null)
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(coordinatesText(typed)),
                  onTap: () => _close(typed),
                ),
              if (_searching)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: l10n.forkPlaceSearching,
                    ),
                  ),
                ),
              if (error != null) FormErrorText(error),
              if (matches != null && matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(l10n.forkPlaceSearchNone),
                  ),
                ),
              for (final match in matches ?? const <PlaceMatch>[])
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(match.address),
                  onTap: () => _close(
                    PlaceSpot(
                      latitude: match.latitude,
                      longitude: match.longitude,
                      address: String.fromCharCodes(
                        match.address.runes.take(PlaceSpot.maxAddressLength),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  bool get _searchable {
    final length = _query.text.trim().runes.length;
    return !_searching &&
        length >= _minQueryLength &&
        length <= _maxQueryLength;
  }
}
