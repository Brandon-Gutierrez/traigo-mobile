import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../team/domain/my_week.dart';
import '../domain/kpi_plan.dart';

class KpiPlansApiRepository implements KpiPlansRepository {
  KpiPlansApiRepository(this.api);
  final ApiClient api;
  static const path = '/control/kpi-plans';

  @override
  Future<KpiPlanning> list({bool mine = false}) async =>
      KpiPlanning.fromJson(await api.get(mine ? '/me/kpi-plans' : path));

  @override
  Future<void> save(Json data, {String? id, required String requestKey}) async {
    if (id == null) {
      await api.post(path, body: data, idempotencyKey: requestKey);
    } else {
      await api.put('$path/$id', body: data);
    }
  }

  @override
  Future<void> submitEvidence(String resultId, NewEvidence evidence) async {
    await api.postMultipart(
      ApiPaths.myEvidence(resultId),
      fields: evidence.fields,
      file: evidence.file,
      idempotencyKey: evidence.clientUuid,
    );
  }

  @override
  Future<void> review(String resultId, double actual) async {
    await api.post(
      ApiPaths.controlKpiValidate(resultId),
      body: {'actual': actual},
    );
  }
}
