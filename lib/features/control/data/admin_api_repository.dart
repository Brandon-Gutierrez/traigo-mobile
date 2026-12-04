import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../../core/network/paged_result.dart';
import '../domain/admin.dart';

class AdminApiRepository implements AdminRepository {
  AdminApiRepository(this._api);

  final ApiClient _api;

  @override
  Future<String?> storePaymentQr() async {
    final json = await _api.get(ApiPaths.storePaymentQr);
    return json.obj('data').strOrNull('payment_qr_url');
  }

  @override
  Future<void> uploadStorePaymentQr(
    UploadFile file, {
    required String requestKey,
  }) async {
    await _api.postMultipart(
      ApiPaths.storePaymentQr,
      fields: const {},
      fileField: 'qr',
      file: file,
      idempotencyKey: requestKey,
    );
  }

  @override
  Future<void> removeStorePaymentQr() async {
    await _api.delete(ApiPaths.storePaymentQr);
  }

  @override
  Future<PriceSheet> priceSheet(String productId) async =>
      _sheet(await _api.get(ApiPaths.controlProduct(productId)));

  @override
  Future<PriceSheet> proposePrice(
    String productId,
    PriceValues proposed, {
    String? reason,
  }) async => _sheet(
    await _api.post(
      ApiPaths.controlPriceChanges(productId),
      body: {
        'price_unit': ?proposed.priceUnit?.toApi(),
        'price_wholesale': ?proposed.priceWholesale?.toApi(),
        'wholesale_min_qty': ?proposed.wholesaleMinQty,
        'commission_pct': ?proposed.commissionPct?.toStringAsFixed(2),
        'cost': ?proposed.cost?.toApi(),
        'reason': reason,
      },
    ),
  );

  @override
  Future<PagedResult<AuditEntry>> audit({int page = 1}) async {
    final json = await _api.get(ApiPaths.controlAudit, query: {'page': page});
    return PagedResult.fromJson(json, AuditEntry.fromJson);
  }

  @override
  Future<List<int>> downloadReport(
    ReportType type, {
    required String period,
    ReportOptions? options,
  }) {
    final query = <String, Object?>{'period': period};
    if (options != null) {
      if (options.summaryOnly) {
        query['summary'] = 1;
      } else {
        switch (type) {
          case ReportType.week:
            query['include_deliverables'] = options.includeDetail ? 1 : 0;
          case ReportType.cash:
            if (options.includeDetail) query['only_differences'] = 1;
          case ReportType.commissions:
            if (options.includeDetail) query['separate_adjustments'] = 1;
        }
      }
    }
    return _api.download(ApiPaths.controlReport(type.apiValue), query: query);
  }

  @override
  Future<List<ReportFact>> previewReport(
    ReportType type, {
    required String period,
  }) async {
    final json = await _api.get(
      ApiPaths.controlReport(type.apiValue),
      query: {'period': period, 'preview': 1},
    );
    return json.list('data').map(ReportFact.fromJson).toList();
  }

  @override
  Future<SystemStatus> systemStatus() async {
    final json = await _api.get(ApiPaths.controlSystemStatus);
    return SystemStatus.fromJson(json.obj('data'));
  }

  @override
  Future<List<TeamAccount>> members() async {
    final json = await _api.get(ApiPaths.controlMembers);
    return json.list('data').map(TeamAccount.fromJson).toList();
  }

  @override
  Future<void> revokeSessions(String memberId) =>
      _api.postNoContent(ApiPaths.controlMemberRevoke(memberId));

  PriceSheet _sheet(Json json) => PriceSheet.fromJson(json.obj('data'));
}
