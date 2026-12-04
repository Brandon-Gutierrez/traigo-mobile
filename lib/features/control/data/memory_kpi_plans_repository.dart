import '../../../core/demo/demo_backend.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/json.dart';
import '../../auth/domain/auth.dart';
import '../../team/data/team_api_repository.dart' show apiDate;
import '../../team/domain/my_week.dart';
import '../domain/kpi_plan.dart';

/// Programaciones de la demo; comparte estado entre las sesiones del equipo.
class MemoryKpiPlansRepository implements KpiPlansRepository {
  MemoryKpiPlansRepository(this.member, this.today);
  final Member Function() member;
  final DateTime Function() today;
  final List<Json> _plans = [];
  final Set<String> _saved = {};
  int _sequence = 0;

  void _admin() {
    if (!member().role.isControlSide) {
      throw const ValidationException(
        message: 'No tienes permiso para programar KPI.',
      );
    }
  }

  @override
  Future<KpiPlanning> list({bool mine = false}) async {
    if (!mine) _admin();
    final date = apiDate(today());
    final plans = [
      for (final plan in _plans)
        if (!mine || plan['member_id'] == member().id)
          KpiPlan.fromJson({
            ...plan,
            'editable': (plan['starts_on'] as String).compareTo(date) > 0,
            'started': (plan['starts_on'] as String).compareTo(date) <= 0,
            'accepts_evidence':
                (plan['starts_on'] as String).compareTo(date) <= 0,
          }),
    ];
    return KpiPlanning(
      plans: plans,
      members: [
        for (final m in DemoBackend.members)
          if (!m.role.isControlSide) KpiPerson(m.id, m.name),
      ],
      weeks: [
        for (var n = 0; n < 6; n++)
          KpiWeekOption(
            'Semana ${n + 2}',
            DateTime(2026, 12, 7 + n * 7),
            DateTime(2026, 12, 13 + n * 7),
          ),
      ],
    );
  }

  @override
  Future<void> save(Json data, {String? id, required String requestKey}) async {
    _admin();
    if (_saved.contains(requestKey)) return;
    final index = _plans.indexWhere((p) => p['id'] == id);
    final date = apiDate(today());
    if (index >= 0 &&
        (_plans[index]['starts_on'] as String).compareTo(date) <= 0) {
      throw const ValidationException(
        message: 'El período ya empezó. Sus KPI no se pueden modificar.',
      );
    }
    if ((data['starts_on'] as String).compareTo(date) <= 0) {
      throw const ValidationException(
        message: 'El inicio debe ser posterior a hoy.',
      );
    }
    if (_plans.any(
      (p) =>
          p['id'] != id &&
          p['member_id'] == data['member_id'] &&
          p['starts_on'] == data['starts_on'] &&
          p['ends_on'] == data['ends_on'],
    )) {
      throw const ValidationException(
        message: 'Esa persona ya tiene KPI para estas fechas. Edita su programación.',
      );
    }
    final indicators = data.list('indicators');
    if ((indicators.fold<double>(
                  0,
                  (sum, i) => sum + double.parse('${i['weight_percent']}'),
                ) -
                100)
            .abs() >
        0.0001) {
      throw const ValidationException(message: 'Los pesos deben sumar 100 %.');
    }
    final plan = <String, dynamic>{
      ...data,
      'id': id ?? 'plan-${++_sequence}',
      'member_name': DemoBackend.members
          .firstWhere((m) => m.id == data['member_id'])
          .name,
      'minimum_percent': data['minimum_percent'],
      'score_percent': 0,
      'complete': false,
      'indicators': [
        for (final i in indicators)
          {
            ...i,
            'id': 'result-${++_sequence}',
            'weight': double.parse('${i['weight_percent']}') / 100,
            'actual': null,
            'evidence_status': 'missing',
            'evidence': <Json>[],
          },
      ],
    };
    if (index < 0) {
      _plans.add(plan);
    } else {
      _plans[index] = plan;
    }
    _saved.add(requestKey);
  }

  @override
  Future<void> submitEvidence(String resultId, NewEvidence evidence) async {
    for (final plan in _plans) {
      for (final item in (plan['indicators'] as List).cast<Json>()) {
        if (item['id'] != resultId) continue;
        if (plan['member_id'] != member().id ||
            (plan['starts_on'] as String).compareTo(apiDate(today())) > 0) {
          throw const ValidationException(
            message: 'Ese período todavía no admite evidencia.',
          );
        }
        item['evidence_status'] = 'in_review';
        (item['evidence'] as List).add({
          'id': 'e-${++_sequence}',
          'kind': evidence.kind.apiValue,
          'status': 'in_review',
          'submitted_at': today().toIso8601String(),
          'url': evidence.url ?? evidence.file?.path,
          'note': evidence.note,
          'order_id': evidence.orderId,
        });
        return;
      }
    }
  }

  @override
  Future<void> review(String resultId, double actual) async {
    _admin();
    for (final plan in _plans) {
      for (final item in (plan['indicators'] as List).cast<Json>()) {
        if (item['id'] != resultId) continue;
        if ((plan['starts_on'] as String).compareTo(apiDate(today())) > 0) {
          throw const ValidationException(
            message: 'Ese período todavía no empieza.',
          );
        }
        item['actual'] = actual;
        item['evidence_status'] = 'validated';
        for (final e in (item['evidence'] as List).cast<Json>()) {
          e['status'] = 'validated';
        }
        final indicators = (plan['indicators'] as List).cast<Json>();
        plan['score_percent'] = indicators.fold<double>(
          0,
          (sum, i) =>
              sum +
              double.parse('${i['weight']}') *
                  100 *
                  (double.parse('${i['actual'] ?? 0}') /
                          double.parse('${i['target']}'))
                      .clamp(0, 1),
        );
        plan['complete'] = indicators.every((i) => i['actual'] != null);
      }
    }
  }
}
