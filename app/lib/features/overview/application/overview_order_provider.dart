import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_mobile/core/repositories/list_preferences.dart';
import 'package:vikunja_mobile/core/repositories/list_preferences_providers.dart';

part 'overview_order_provider.g.dart';

@riverpod
Stream<OverviewOrder> overviewOrder(Ref ref) =>
    ref.watch(listPreferencesProvider)?.watchOverviewOrder() ??
    Stream.value(OverviewOrder.focus);
