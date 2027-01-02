import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/auth/auth_providers.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';
import 'package:vikunja_mobile/core/sync/sync_providers.dart';
import 'package:vikunja_mobile/core/sync/sync_status.dart';

part 'running_timer.g.dart';

final _log = Logger('RunningTimer');

/// The active account where it can track time; null while nobody is signed
/// in, for a link-share guest and on a server without time tracking.
@Riverpod(keepAlive: true)
({String id, int userId})? timeTrackingAccount(Ref ref) => ref.watch(
  accountsProvider.select((accounts) {
    final entry = accounts.value?.activeAccount;
    return entry == null ||
            entry.account.isLinkShare ||
            !entry.connection.capabilities.has(Capability.timeTracking)
        ? null
        : (id: entry.account.id, userId: entry.account.userId);
  }),
);

/// The user's timer as the server last said; null while none runs or it is
/// not known. Online only, and read again after each sync, as the timer may
/// be started and stopped on the web.
@Riverpod(keepAlive: true)
class RunningTimer extends _$RunningTimer {
  TimeEntriesPort? _port;
  var _changes = 0;

  @override
  Future<TimeEntry?> build() async {
    final account = ref.watch(timeTrackingAccountProvider);
    if (account == null) return null;
    final port = ref.watch(timeEntriesPortProvider(account.id));
    _port = port;
    var syncedAt = _syncedAt(ref.read(syncStatusProvider).value);
    ref.listen(syncStatusProvider, (_, status) {
      final at = _syncedAt(status.value);
      if (at == null || at == syncedAt) return;
      syncedAt = at;
      unawaited(_refresh(port, account.userId));
    });
    return await _read(port, account.userId);
  }

  static DateTime? _syncedAt(SyncStatus? status) => switch (status) {
    SyncIdle(:final lastSyncedAt) => lastSyncedAt,
    _ => null,
  };

  Future<TimeEntry?> _read(TimeEntriesPort port, int userId) async {
    try {
      return await port.running(userId);
    } on Object catch (error) {
      _log.info('Reading the running timer failed: ${error.runtimeType}');
      return state.value;
    }
  }

  Future<void> _refresh(TimeEntriesPort port, int userId) async {
    final changes = _changes;
    final entry = await _read(port, userId);
    // An answer from before a tap does not know of it.
    if (ref.mounted && changes == _changes) state = AsyncData(entry);
  }

  /// Ends the timer before, if any. Throws its `VikunjaFailure`.
  Future<void> start(TimerTarget target) => _change(
    (port) => port.start(
      taskId: target.taskId,
      projectId: target.projectId,
      comment: target.comment,
    ),
  );

  /// Throws its `VikunjaFailure`.
  Future<void> stop() => _change((port) async {
    await port.stop();
    return null;
  });

  Future<void> _change(
    Future<TimeEntry?> Function(TimeEntriesPort port) send,
  ) async {
    final port = _port;
    if (port == null) return;
    _changes++;
    final entry = await send(port);
    _changes++;
    if (ref.mounted) state = AsyncData(entry);
  }
}
