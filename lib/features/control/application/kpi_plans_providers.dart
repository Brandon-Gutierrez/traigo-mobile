import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../auth/application/session_controller.dart';
import '../data/kpi_plans_api_repository.dart';
import '../data/memory_kpi_plans_repository.dart';
import '../domain/kpi_plan.dart';

final kpiPlansRepositoryProvider = Provider<KpiPlansRepository>((ref) {
  if (ref.watch(appConfigProvider).isDemo) {
    return MemoryKpiPlansRepository(
      () => ref.read(sessionControllerProvider).value!.member,
      () => ref.read(todayProvider)(),
    );
  }
  return KpiPlansApiRepository(ref.watch(apiClientProvider));
});

final kpiPlanningProvider = FutureProvider.autoDispose<KpiPlanning>((ref) {
  ref.watch(sessionMemberIdProvider);
  return ref.watch(kpiPlansRepositoryProvider).list();
});

final myKpiPlanningProvider = FutureProvider.autoDispose<KpiPlanning>((ref) {
  ref.watch(sessionMemberIdProvider);
  return ref.watch(kpiPlansRepositoryProvider).list(mine: true);
});
