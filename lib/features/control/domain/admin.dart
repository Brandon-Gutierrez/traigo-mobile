/// La pestaña «Más»: precios, historial, reportes, respaldo y accesos.
library;

import '../../../core/money/money.dart';
import '../../../core/network/json.dart';
import '../../../core/network/paged_result.dart';
import '../../../core/network/upload_file.dart';

class PriceValues {
  const PriceValues({
    this.priceUnit,
    this.priceWholesale,
    this.wholesaleMinQty,
    this.commissionPct,
    this.cost,
  });

  factory PriceValues.fromJson(Json json) => PriceValues(
    priceUnit: json.moneyOrNull('price_unit'),
    priceWholesale: json.moneyOrNull('price_wholesale'),
    wholesaleMinQty: json.integerOrNull('wholesale_min_qty'),
    commissionPct: json['commission_pct'] == null
        ? null
        : json.rate('commission_pct'),
    cost: json.moneyOrNull('cost'),
  );

  final Money? priceUnit;
  final Money? priceWholesale;
  final int? wholesaleMinQty;

  /// % por producto. `null` = por definir.
  final double? commissionPct;
  final Money? cost;
}

/// Un cambio propuesto que espera la aprobación de Dirección.
class PriceChange {
  const PriceChange({
    required this.id,
    required this.proposed,
    required this.requestedBy,
    required this.requestedAt,
    this.reason,
  });

  factory PriceChange.fromJson(Json json) => PriceChange(
    id: json.str('id'),
    proposed: PriceValues.fromJson(json.obj('proposed')),
    requestedBy: json.str('requested_by'),
    requestedAt: json.date('requested_at'),
    reason: json.strOrNull('reason'),
  );

  final String id;

  /// Solo trae los valores que cambian.
  final PriceValues proposed;
  final String requestedBy;
  final DateTime requestedAt;
  final String? reason;
}

class PriceSheet {
  const PriceSheet({
    required this.productId,
    required this.itemCode,
    required this.name,
    required this.category,
    required this.current,
    this.pendingChange,
  });

  factory PriceSheet.fromJson(Json json) {
    final pending = json.objOrNull('pending_change');
    return PriceSheet(
      productId: json.str('product_id'),
      itemCode: json.str('item_code'),
      name: json.str('name'),
      category: json.str('category'),
      current: PriceValues.fromJson(json.obj('current')),
      pendingChange: pending == null ? null : PriceChange.fromJson(pending),
    );
  }

  final String productId;
  final String itemCode;
  final String name;
  final String category;

  /// El costo solo lo reciben Jime y Dirección.
  final PriceValues current;
  final PriceChange? pendingChange;
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.at,
    required this.actorName,
    required this.description,
  });

  factory AuditEntry.fromJson(Json json) => AuditEntry(
    id: json.str('id'),
    at: json.date('at'),
    actorName: json.str('actor_name'),
    description: json.str('description'),
  );

  final String id;
  final DateTime at;
  final String actorName;

  /// Ya redactado en español por el servidor.
  final String description;
}

class SystemStatus {
  const SystemStatus({this.lastBackupAt, this.restoreTestedAt});

  factory SystemStatus.fromJson(Json json) => SystemStatus(
    lastBackupAt: json.dateOrNull('last_backup_at'),
    restoreTestedAt: json.dateOrNull('restore_tested_at'),
  );

  final DateTime? lastBackupAt;
  final DateTime? restoreTestedAt;
}

/// Una cuenta del equipo, para reponer su PIN o cerrar sus sesiones.
class TeamAccount {
  const TeamAccount({
    required this.id,
    required this.code,
    required this.name,
    required this.title,
  });

  factory TeamAccount.fromJson(Json json) => TeamAccount(
    id: json.str('id'),
    code: json.str('code'),
    name: json.str('name'),
    title: json.str('title'),
  );

  final String id;
  final String code;
  final String name;
  final String title;
}

enum ReportType {
  /// KPI, bonos, cierre y pagos de una semana (`period`: número de semana).
  week('week'),

  /// Caja de un día por forma de pago (`period`: fecha).
  cash('cash'),

  /// Comisiones de un mes por persona y producto (`period`: `2026-12`).
  commissions('commissions');

  const ReportType(this.apiValue);
  final String apiValue;
}

class ReportOptions {
  const ReportOptions({this.summaryOnly = false, this.includeDetail = false});

  final bool summaryOnly;

  /// Opción de detalle propia del reporte. Semana incluye entregas por defecto.
  final bool includeDetail;
}

class ReportFact {
  const ReportFact(this.label, this.value, {this.unit});

  factory ReportFact.fromJson(Json json) => ReportFact(
    json.str('label'),
    json['value'],
    unit: json.strOrNull('unit'),
  );

  final String label;
  final Object? value;
  final String? unit;

  String get displayValue => switch (value) {
    null => 'Pendiente',
    final num amount when unit == 'Bs' => Money.fromJson(amount).format(),
    final num percent when unit == '%' =>
      '${percent.toString().replaceFirst('.', ',')} %',
    final value => value.toString(),
  };
}

abstract interface class AdminRepository {
  Future<String?> storePaymentQr();

  Future<void> uploadStorePaymentQr(
    UploadFile file, {
    required String requestKey,
  });

  Future<void> removeStorePaymentQr();

  Future<PriceSheet> priceSheet(String productId);

  /// Solo se envían los valores que cambian; quedan esperando a Dirección.
  Future<PriceSheet> proposePrice(
    String productId,
    PriceValues proposed, {
    String? reason,
  });

  Future<PagedResult<AuditEntry>> audit({int page = 1});

  /// El archivo de Excel.
  Future<List<int>> downloadReport(
    ReportType type, {
    required String period,
    ReportOptions? options,
  });

  Future<List<ReportFact>> previewReport(
    ReportType type, {
    required String period,
  });

  Future<SystemStatus> systemStatus();

  /// Las cuentas del equipo (sin Jime ni Dirección).
  Future<List<TeamAccount>> members();

  /// Para quien olvidó su PIN. Cierra sus sesiones.

  /// Celular perdido: cierra todas las sesiones de la persona.
  Future<void> revokeSessions(String memberId);
}
