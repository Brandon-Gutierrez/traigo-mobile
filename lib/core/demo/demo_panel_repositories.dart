/// Repositorios de prueba del panel de Jime y de Dirección. Aplican quién
/// puede hacer qué y delegan en la demo.
library;

import '../../features/control/domain/admin.dart';
import '../../features/control/domain/control_orders.dart';
import '../../features/control/domain/payouts.dart';
import '../../features/control/domain/review.dart';
import '../../features/management/domain/authorizations.dart';
import '../../features/team/domain/my_week.dart';
import '../../features/warehouse/domain/warehouse.dart';
import '../network/api_exception.dart';
import '../network/paged_result.dart';
import 'demo_backend.dart';

abstract class _Panel {
  const _Panel(this.backend, this.latency);

  final DemoBackend backend;
  final Duration latency;

  Future<T> admin<T>(T Function() action) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    backend.requireControlSide();
    return action();
  }
}

class DemoReviewRepository extends _Panel implements ReviewRepository {
  const DemoReviewRepository(super.backend, super.latency);

  @override
  Future<List<PendingItem>> pending({PendingType? type}) =>
      admin(() => backend.control.pending(type: type));

  @override
  Future<PaymentReview> payment(String id) =>
      admin(() => backend.control.paymentReview(id));

  @override
  Future<PaymentReview> confirmPayment(
    String id, {
    required bool amountMatches,
    required bool destinationOk,
    DateTime? receivedAt,
  }) => admin(
    () => backend.control.confirmPayment(
      id,
      amountMatches: amountMatches,
      destinationOk: destinationOk,
      actor: backend.requireMember().firstName,
    ),
  );

  @override
  Future<PaymentReview> rejectPayment(String id, {required String reason}) =>
      admin(
        () => backend.control.rejectPayment(
          id,
          reason,
          actor: backend.requireMember().firstName,
        ),
      );

  @override
  Future<EvidenceReview> evidence(String resultId) =>
      admin(() => backend.control.evidenceReview(resultId));

  @override
  Future<EvidenceReview> validateResult(
    String resultId, {
    required double actual,
    String? note,
  }) => admin(() => backend.control.validateResult(resultId, actual));

  @override
  Future<EvidenceReview> observeResult(
    String resultId, {
    required String note,
  }) => admin(() => backend.control.observeResult(resultId, note));

  @override
  Future<CashDay> cashClosing(String id) =>
      admin(() => backend.warehouse.closingById(id));

  @override
  Future<CashDay> validateCashClosing(String id) =>
      admin(() => backend.control.validateCashClosing(id));

  @override
  Future<CashDay> observeCashClosing(String id, {required String note}) =>
      admin(() => backend.control.observeCashClosing(id, note));

  @override
  Future<List<Deliverable>> deliverables() =>
      admin(() => backend.team.allDeliverables());

  @override
  Future<Deliverable> validateDeliverable(
    String id, {
    required DateTime deliveredOn,
  }) => admin(() => backend.control.validateDeliverable(id, deliveredOn));

  @override
  Future<Deliverable> rejectDeliverable(String id, {required String note}) =>
      admin(() => backend.control.rejectDeliverable(id, note));

  @override
  Future<void> returnOrder(String orderId, {required String reason}) =>
      admin(() => backend.control.returnOrder(orderId, reason));

  @override
  Future<void> markDuplicate(
    String orderId, {
    required String originalOrderId,
  }) => admin(() => backend.control.markDuplicate(orderId, originalOrderId));

  @override
  Future<PagedResult<ControlOrderSummary>> orders({
    String? search,
    int page = 1,
  }) => admin(() => backend.control.orders(search: search, page: page));

  @override
  Future<ControlOrder> order(String id) =>
      admin(() => backend.control.order(id));

  @override
  Future<MyWeek> memberWeek(String memberId, {int? weekNumber}) =>
      admin(() => backend.team.weekOf(memberId));
}

class DemoPayoutsRepository extends _Panel implements PayoutsRepository {
  const DemoPayoutsRepository(super.backend, super.latency);

  @override
  Future<ComplianceWeek> compliance({int? weekNumber}) =>
      admin(() => backend.control.compliance(weekNumber: weekNumber));

  @override
  Future<WeeklyClosing> weeklyClosing({int? weekNumber}) =>
      admin(() => backend.control.weeklyClosing(weekNumber: weekNumber));

  @override
  Future<WeeklyClosing> sendWeeklyClosing(
    int weekNumber, {
    required bool duplicatesCleared,
    Map<String, String> closePending = const {},
    String? observations,
  }) => admin(
    () => backend.control.sendWeeklyClosing(
      weekNumber,
      duplicatesCleared: duplicatesCleared,
      closePending: closePending,
      observations: observations,
      sender: backend.requireMember(),
    ),
  );

  @override
  Future<WeekBonus> bonus({int? weekNumber}) =>
      admin(() => backend.control.bonus(weekNumber: weekNumber));

  @override
  Future<WeekBonus> markBonusPaid(int weekNumber, String memberId) =>
      admin(() => backend.control.markBonusPaid(weekNumber, memberId));

  @override
  Future<MonthCommissions> commissions(String month) =>
      admin(() => backend.control.commissions(month));

  @override
  Future<MonthCommissions> sendCommissions(String month) =>
      admin(() => backend.control.sendCommissions(month));

  @override
  Future<MonthCommissions> markCommissionsPaid(String month) =>
      admin(() => backend.control.markCommissionsPaid(month));
}

class DemoAdminRepository extends _Panel implements AdminRepository {
  const DemoAdminRepository(super.backend, super.latency);

  @override
  Future<String?> storePaymentQr() =>
      admin(() => backend.control.storePaymentQr);

  @override
  Future<void> uploadStorePaymentQr(
    UploadFile file, {
    required String requestKey,
  }) => admin(
    () => backend.control.changeStorePaymentQr(
      Uri.file(file.path).toString(),
      backend.requireMember().firstName,
    ),
  );

  @override
  Future<void> removeStorePaymentQr() => admin(
    () => backend.control.changeStorePaymentQr(
      null,
      backend.requireMember().firstName,
    ),
  );

  @override
  Future<PriceSheet> priceSheet(String productId) =>
      admin(() => backend.control.priceSheet(productId));

  @override
  Future<PriceSheet> proposePrice(
    String productId,
    PriceValues proposed, {
    String? reason,
  }) => admin(
    () => backend.control.proposePrice(
      productId,
      proposed,
      reason: reason,
      requester: backend.requireMember(),
    ),
  );

  @override
  Future<PagedResult<AuditEntry>> audit({int page = 1}) =>
      admin(() => backend.control.auditPage(page));

  @override
  Future<List<int>> downloadReport(
    ReportType type, {
    required String period,
    ReportOptions? options,
  }) => admin(
    () => throw const ValidationException(
      message: 'En la demo no se genera el Excel: lo arma el backend.',
    ),
  );

  @override
  Future<List<ReportFact>> previewReport(
    ReportType type, {
    required String period,
  }) async => const [];

  @override
  Future<SystemStatus> systemStatus() =>
      admin(() => backend.control.systemStatus());

  @override
  Future<List<TeamAccount>> members() =>
      admin(() => backend.control.accounts());

  @override
  Future<void> revokeSessions(String memberId) =>
      admin(() => backend.control.revokeSessions(memberId));
}

class DemoManagementRepository extends _Panel implements ManagementRepository {
  const DemoManagementRepository(super.backend, super.latency);

  @override
  Future<List<AuthorizationItem>> pending() =>
      admin(() => backend.control.authorizations());

  @override
  Future<AuthorizationDetail> detail(AuthorizationType type, String id) =>
      admin(
        () => backend.control.authorization(
          type,
          id,
          reviewer: backend.requireMember(),
        ),
      );

  @override
  Future<void> approve(AuthorizationType type, String id) => admin(
    () => backend.control.approve(type, id, reviewer: backend.requireMember()),
  );

  @override
  Future<void> sendBack(
    AuthorizationType type,
    String id, {
    required String reason,
  }) => admin(() => backend.control.sendBack(type, id, reason));
}
