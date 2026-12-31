import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/repositories/place_repository.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/announce.dart';
import 'package:vikunja_mobile/features/common/presentation/form_parts.dart';
import 'package:vikunja_mobile/features/common/presentation/loading_placeholder.dart';
import 'package:vikunja_mobile/features/places/presentation/place_texts.dart';
import 'package:vikunja_mobile/features/tasks/presentation/pickers/picker_sheet.dart';

final _log = Logger('PlacePicker');

/// Lets the user tick the places of [task], which the server must have, and
/// create one by its name. Done sends the changes and closes; what fails
/// keeps the sheet open with the reason. Someone else's places on the task
/// are listed too, and can only be taken off.
Future<void> editTaskPlaces(BuildContext context, Task task) =>
    showPickerSheet<void>(
      context,
      heightFactor: 0.9,
      builder: (context, scrollController) =>
          PlacePicker(task: task, scrollController: scrollController),
    );

class PlacePicker extends ConsumerStatefulWidget {
  const new({required this.task, this.scrollController, super.key});

  final Task task;
  final ScrollController? scrollController;

  @override
  ConsumerState<PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends ConsumerState<PlacePicker> {
  final _query = TextEditingController();

  /// On the task as far as this sheet knows.
  late final Map<int, TaskPlace> _onTask = {
    for (final place in widget.task.places) place.id: place,
  };
  late final Set<int> _ticked = {..._onTask.keys};
  var _busy = false;
  var _reading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(Future(_read));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    try {
      await ref.read(placeRepositoryProvider)?.refresh();
    } on Object catch (error) {
      _log.info('Reading the places failed: ${error.runtimeType}');
      if (mounted) {
        setState(() => _error = placeFailureText(context.l10n, error));
      }
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  void _toggle(int id) => setState(() {
    if (!_ticked.remove(id)) _ticked.add(id);
  });

  /// Runs [change] with the sheet waiting; answers whether it went through.
  Future<bool> _run(
    Future<void> Function(PlaceRepository repository) change, {
    bool onTask = false,
  }) async {
    final repository = ref.read(placeRepositoryProvider);
    if (repository == null || _busy) return false;
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await change(repository);
    } on Object catch (failure) {
      _log.warning('Changing places failed: ${failure.runtimeType}');
      unawaited(HapticFeedback.heavyImpact());
      error = placeFailureText(l10n, failure, onTask: onTask);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
    return error == null;
  }

  Future<void> _create(String title) async {
    final created = await _run((repository) async {
      final place = await repository.create(title, const []);
      _ticked.add(place.id);
    });
    if (created && mounted) setState(_query.clear);
  }

  Future<void> _done(List<Place> own) async {
    final route = ModalRoute.of(context);
    final announcer = Announcer.of(context);
    final l10n = context.l10n;
    final added = [
      for (final place in own)
        if (_ticked.contains(place.id) && !_onTask.containsKey(place.id)) place,
    ];
    final removed = [
      for (final id in _onTask.keys)
        if (!_ticked.contains(id)) id,
    ];
    if (added.isEmpty && removed.isEmpty) {
      closeSheet(route);
      return;
    }
    final sent = await _run(onTask: true, (repository) async {
      // One at a time: the server locks the task for each.
      for (final id in removed) {
        await repository.detach(widget.task.id, id);
        _onTask.remove(id);
      }
      for (final place in added) {
        await repository.attach(widget.task.id, place);
        _onTask[place.id] = place.reference;
      }
    });
    if (!sent) return;
    announcer.say(l10n.forkTaskPlacesChanged);
    closeSheet(route);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final stored = ref.watch(storedPlacesProvider).value;
    final own = stored ?? const <Place>[];
    final ownIds = {for (final place in own) place.id};
    final query = _query.text.trim();
    final listed = [
      for (final place in own) place.reference,
      for (final place in _onTask.values)
        if (!ownIds.contains(place.id)) place,
    ];
    final shown = [
      for (final place in listed)
        if (place.title.toLowerCase().contains(query.toLowerCase())) place,
    ];
    final creatable =
        stored != null &&
        isPlaceTitle(query) &&
        !own.any((place) => place.title.toLowerCase() == query.toLowerCase());
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerHeader(
          title: l10n.forkPlacePickerTitle,
          actionLabel: _busy ? l10n.forkPlaceSaving : l10n.pickerDone,
          onAction: _busy ? null : () => unawaited(_done(own)),
        ),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  controller: _query,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [
                    CodePointLimitFormatter(Place.maxTitleLength),
                  ],
                  decoration: InputDecoration(
                    labelText: l10n.forkPlacePickerSearch,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (error != null) FormErrorText(error),
              if (creatable)
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(
                    l10n.forkPlacePickerCreate(query),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  enabled: !_busy,
                  onTap: () => unawaited(_create(query)),
                ),
              for (final place in shown)
                CheckboxListTile.adaptive(
                  value: _ticked.contains(place.id),
                  onChanged: _busy ? null : (_) => _toggle(place.id),
                  secondary: const Icon(Icons.place_outlined),
                  title: Text(place.title),
                ),
              if (stored == null && _reading)
                LoadingPlaceholder(label: l10n.forkPlacesLoading)
              else if (stored != null && listed.isEmpty && !creatable)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.forkPlacesEmptyBody,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
