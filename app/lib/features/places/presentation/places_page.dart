import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/layout/readable_app_bar.dart';
import 'package:vikunja_mobile/app/layout/readable_width.dart';
import 'package:vikunja_mobile/app/router/app_router.dart';
import 'package:vikunja_mobile/app/router/pushed_pages.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/centered_scroll_view.dart';
import 'package:vikunja_mobile/features/common/presentation/empty_state.dart';
import 'package:vikunja_mobile/features/common/presentation/menu_items.dart';
import 'package:vikunja_mobile/features/common/presentation/online_only_fab.dart';
import 'package:vikunja_mobile/features/common/presentation/refreshable_list.dart';
import 'package:vikunja_mobile/features/common/presentation/screen_title.dart';
import 'package:vikunja_mobile/features/common/presentation/section_card.dart';
import 'package:vikunja_mobile/features/places/presentation/open_in_maps.dart';
import 'package:vikunja_mobile/features/places/presentation/place_texts.dart';
import 'package:vikunja_mobile/features/sync/application/offline_state.dart';
import 'package:vikunja_mobile/features/tasks/presentation/confirm_dialog.dart';

final _log = Logger('Places');

enum _PlaceAction { openMap, edit, delete }

/// The user's own places by title, as last read, and read again when the
/// page opens and on pull to refresh. A place opens its form; its menu
/// shows its first location in the map app and deletes it. The first card
/// leads to the tasks near the user, on a device that can tell where it is.
class PlacesPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends ConsumerState<PlacesPage>
    with RefreshableList<PlacesPage> {
  int? _busyPlaceId;

  @override
  ProviderListenable<Object?> get repositoryProvider => placeRepositoryProvider;

  @override
  Future<void>? startRefresh() => ref.read(placeRepositoryProvider)?.refresh();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(refresh());
    });
  }

  Future<void> _delete(Place place) async {
    final repository = ref.read(placeRepositoryProvider);
    if (repository == null || _busyPlaceId != null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmAdaptive(
      context,
      title: l10n.forkPlaceDeleteTitle(place.title),
      body: l10n.forkPlaceDeleteBody,
      confirmLabel: l10n.forkPlaceDelete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busyPlaceId = place.id);
    var text = l10n.forkPlaceDeleted;
    try {
      await repository.delete(place.id);
      unawaited(HapticFeedback.selectionClick());
    } on Object catch (error) {
      _log.warning('Deleting a place failed: ${error.runtimeType}');
      unawaited(HapticFeedback.heavyImpact());
      text = placeFailureText(l10n, error);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
    if (mounted) setState(() => _busyPlaceId = null);
  }

  void _edit(Place place) =>
      unawaited(context.pushPage<void>(AppRoutes.placeEdit(place.id)));

  void _onAction(Place place, _PlaceAction action) => switch (action) {
    _PlaceAction.openMap => unawaited(
      openSpotInMapsOrSay(context, ref, place.spots.first, place.title),
    ),
    _PlaceAction.edit => _edit(place),
    _PlaceAction.delete => unawaited(_delete(place)),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final offline = ref.watch(offlineProvider) != null;
    final places = switch (ref.watch(storedPlacesProvider)) {
      AsyncValue(value: final places?) => AsyncData(places),
      AsyncError(:final error, :final stackTrace) => AsyncError<List<Place>>(
        error,
        stackTrace,
      ),
      _ => const AsyncLoading<List<Place>>(),
    };
    return Scaffold(
      appBar: ReadableAppBar(
        maxWidth: ReadableWidth.form,
        title: ScreenTitle(l10n.forkPlaces),
        actions: [RefreshButton(onPressed: refreshing ? null : refresh)],
      ),
      floatingActionButton: OnlineOnlyFab(
        icon: Icons.add_location_alt_outlined,
        label: l10n.forkPlaceNew,
        offline: offline,
        offlineReason: l10n.forkPlaceNeedsConnection,
        onPressed: () => unawaited(context.pushPage<void>(AppRoutes.placeNew)),
      ),
      body: buildRefreshable(
        places,
        loadingLabel: l10n.forkPlacesLoading,
        maxWidth: ReadableWidth.form,
        builder: (value, notice) => value.isEmpty
            ? CenteredScrollView(
                maxWidth: ReadableWidth.form,
                header: notice,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmptyState(
                      icon: Icons.place_outlined,
                      title: l10n.forkPlacesEmptyTitle,
                      body: l10n.forkPlacesEmptyBody,
                    ),
                    // Clear of the floating button.
                    const SizedBox(height: 88),
                  ],
                ),
              )
            : _list(value, notice, offline: offline),
      ),
    );
  }

  Widget _list(List<Place> places, Widget? notice, {required bool offline}) {
    final l10n = context.l10n;
    final locates = ref.watch(positionSourceProvider) != null;
    return ReadableWidth.builder(
      maxWidth: ReadableWidth.form,
      builder: (_, _, inset) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // The page's context still carries the status bar, which the app bar
        // already takes.
        padding:
            MediaQuery.paddingOf(context).copyWith(top: 0) +
            EdgeInsets.fromLTRB(inset, 8, inset, 96),
        children: [
          if (notice != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: notice,
            ),
          if (locates)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: SectionCard(
                children: [
                  ListTile(
                    leading: const Icon(Icons.near_me_outlined),
                    title: Text(l10n.forkNearby),
                    subtitle: Text(l10n.forkNearbyBody),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        unawaited(GoRouter.of(context).push(AppRoutes.nearby)),
                  ),
                ],
              ),
            ),
          SectionCard(
            children: [
              for (final place in places)
                _PlaceRow(
                  key: ValueKey(place.id),
                  place: place,
                  busy: _busyPlaceId == place.id,
                  enabled: _busyPlaceId == null,
                  offline: offline,
                  onTap: () => _edit(place),
                  onAction: (action) => _onAction(place, action),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const new({
    required this.place,
    required this.busy,
    required this.enabled,
    required this.offline,
    required this.onTap,
    required this.onAction,
    super.key,
  });

  final Place place;

  /// Its delete is on its way.
  final bool busy;

  /// False while the delete of any place is on its way.
  final bool enabled;
  final bool offline;
  final VoidCallback onTap;
  final ValueChanged<_PlaceAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final title = place.title.trim().isEmpty ? '–' : place.title;
    return ListTile(
      leading: const Icon(Icons.place_outlined),
      title: Text(title),
      subtitle: Text(
        place.spots.length == 1
            ? spotText(place.spots.single)
            : l10n.forkPlaceLocationCount(place.spots.length),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: enabled ? onTap : null,
      trailing: busy
          ? SizedBox.square(
              dimension: kMinInteractiveDimension,
              child: Center(
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    semanticsLabel: l10n.forkPlaceSaving,
                  ),
                ),
              ),
            )
          : PopupMenuButton<_PlaceAction>(
              tooltip: l10n.forkPlaceOptionsFor(title),
              enabled: enabled,
              icon: Icon(Icons.adaptive.more),
              onSelected: onAction,
              itemBuilder: (context) => [
                if (place.spots.isNotEmpty)
                  menuItem(
                    _PlaceAction.openMap,
                    icon: Icons.map_outlined,
                    label: l10n.forkPlaceOpenMap,
                  ),
                menuItem(
                  _PlaceAction.edit,
                  icon: Icons.edit_outlined,
                  label: l10n.forkPlaceEdit,
                ),
                const PopupMenuDivider(),
                menuItem(
                  _PlaceAction.delete,
                  icon: Icons.delete_outline,
                  label: l10n.forkPlaceDelete,
                  color: offline ? null : colors.error,
                  enabled: !offline,
                  hint: offline ? l10n.forkPlaceNeedsConnection : null,
                ),
              ],
            ),
    );
  }
}
