import '../../../core/network/json.dart';
import '../../team/domain/my_week.dart';

class KpiPlan {
  const KpiPlan({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.label,
    required this.startsOn,
    required this.endsOn,
    required this.minimumPercent,
    required this.editable,
    required this.started,
    required this.indicators,
    required this.scorePercent,
    required this.complete,
    this.acceptsEvidence = false,
    this.weekId,
  });

  factory KpiPlan.fromJson(Json json) => KpiPlan(
    id: json.str('id'),
    memberId: json.str('member_id'),
    memberName: json.str('member_name'),
    label: json.str('label'),
    startsOn: json.date('starts_on'),
    endsOn: json.date('ends_on'),
    minimumPercent: json.rate('minimum_percent'),
    editable: json.flag('editable'),
    started: json.flag('started'),
    indicators: json.list('indicators').map(WeekIndicator.fromJson).toList(),
    acceptsEvidence: json.flag('accepts_evidence'),
    scorePercent: json.rate('score_percent'),
    complete: json.flag('complete'),
    weekId: json.strOrNull('week_id'),
  );
  final String id, memberId, memberName, label;
  final String? weekId;
  final DateTime startsOn, endsOn;
  final double minimumPercent, scorePercent;
  final bool editable, started, complete, acceptsEvidence;
  final List<WeekIndicator> indicators;
}

class KpiPerson {
  const KpiPerson(this.id, this.name);
  final String id, name;
}

class KpiWeekOption {
  const KpiWeekOption(this.label, this.startsOn, this.endsOn);
  final String label;
  final DateTime startsOn, endsOn;
}

class KpiPlanning {
  const KpiPlanning({
    required this.plans,
    this.members = const [],
    this.weeks = const [],
  });
  factory KpiPlanning.fromJson(Json json) => KpiPlanning(
    plans: json.list('data').map(KpiPlan.fromJson).toList(),
    members: json
        .list('members')
        .map((m) => KpiPerson(m.str('id'), m.str('name')))
        .toList(),
    weeks: json
        .list('weeks')
        .map(
          (w) => KpiWeekOption(
            w.str('label'),
            w.date('starts_on'),
            w.date('ends_on'),
          ),
        )
        .toList(),
  );
  final List<KpiPlan> plans;
  final List<KpiPerson> members;
  final List<KpiWeekOption> weeks;
}

abstract interface class KpiPlansRepository {
  Future<KpiPlanning> list({bool mine = false});
  Future<void> save(Json data, {String? id, required String requestKey});
  Future<void> submitEvidence(String resultId, NewEvidence evidence);
  Future<void> review(String resultId, double actual);
}
