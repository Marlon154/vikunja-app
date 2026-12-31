import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';

part 'planner_providers.g.dart';

/// The account's working hours and steps of the planner, as set on the web.
@riverpod
PlannerSettings plannerSettings(Ref ref) =>
    ref.watch(userSettingsProvider.select((stored) => stored.value?.planner)) ??
    const PlannerSettings();

/// The done tasks a day of the planner still shows; none while the account
/// hides them there.
@riverpod
Stream<List<Task>> donePlannedTasks(Ref ref) =>
    ref.watch(plannerSettingsProvider.select((settings) => settings.showDone))
    ? ref.watch(taskRepositoryProvider)?.watchDonePlannedTasks() ??
          const Stream.empty()
    : Stream.value(const []);
