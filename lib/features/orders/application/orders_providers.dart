import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/paged_result.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../../core/providers.dart';
import '../../auth/application/session_controller.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../home/application/home_providers.dart';
import '../../home/domain/home.dart';
import '../domain/orders.dart';

typedef OrdersPageQuery = ({OrderFilter filter, int page});

final myCommissionsProvider = FutureProvider.autoDispose<MonthCommission?>((
  ref,
) async {
  final member = ref.watch(sessionControllerProvider).value?.member;
  if (member == null) return null;
  if (ref.watch(appConfigProvider).isDemo) {
    if (member.role.isControlSide) {
      return ref.watch(demoBackendProvider).monthCommission(member.id);
    }
    return (await ref.watch(teamHomeProvider.future)).monthCommission;
  }
  final response = await ref
      .watch(apiClientProvider)
      .get(ApiPaths.myCommissions);
  return MonthCommission.fromJson(response.obj('data'));
});

final ordersPageProvider = FutureProvider.autoDispose
    .family<PagedResult<OrderSummary>, OrdersPageQuery>((ref, query) {
      ref.watch(sessionMemberIdProvider);
      return ref
          .watch(ordersRepositoryProvider)
          .list(filter: query.filter, page: query.page);
    });

final orderDetailProvider = FutureProvider.autoDispose
    .family<OrderDetail, String>((ref, id) {
      ref.watch(sessionMemberIdProvider);
      return ref.watch(ordersRepositoryProvider).detail(id);
    });

/// Una venta, un comprobante o una cancelación cambian el Inicio, los pedidos y
/// el stock del catálogo.
void refreshSalesData(WidgetRef ref) {
  ref
    ..invalidate(teamHomeProvider)
    ..invalidate(myCommissionsProvider)
    ..invalidate(ordersPageProvider)
    ..invalidate(orderDetailProvider)
    ..invalidate(catalogPageProvider)
    ..invalidate(productProvider);
}
