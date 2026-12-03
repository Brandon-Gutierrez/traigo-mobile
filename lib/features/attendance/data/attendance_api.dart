import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../../core/network/paged_result.dart';
import '../../../core/providers.dart';
import '../../auth/application/session_controller.dart';

final attendanceApiProvider = Provider<AttendanceApi>(
  (ref) => AttendanceApi(ref.watch(apiClientProvider)),
);

final attendanceStatusProvider = FutureProvider.autoDispose<AttendanceStatus?>((
  ref,
) {
  if (ref.watch(sessionMemberIdProvider) == null) return null;
  return ref.watch(attendanceApiProvider).status();
});

final attendancePeriodsProvider = FutureProvider.autoDispose
    .family<PagedResult<AttendancePeriod>, int>((ref, page) {
      ref.watch(sessionMemberIdProvider);
      return ref.watch(attendanceApiProvider).periods(page);
    });

enum AttendanceKind { entry, exit }

class AttendanceStatus {
  AttendanceStatus.fromJson(Json json)
    : site = json.strOrNull('site'),
      canConfigure = json.flag('can_configure'),
      maxAccuracy = json.integer('max_accuracy_m'),
      center = json.objOrNull('center'),
      lastMarkId = json.strOrNull('last_mark_id'),
      activeEntryId = json.strOrNull('active_entry_id'),
      activeEntryAt = json.dateOrNull('active_entry_at'),
      nextKind = _kind(json.strOrNull('next_kind'));

  final String? site;
  final bool canConfigure;
  final int maxAccuracy;
  final Json? center;
  final String? lastMarkId;
  final String? activeEntryId;
  final DateTime? activeEntryAt;
  final AttendanceKind? nextKind;

  static AttendanceKind? _kind(String? kind) =>
      kind == null ? null : AttendanceKind.values.byName(kind);
}

class AttendancePeriod {
  const AttendancePeriod({required this.id, this.entryAt, this.exitAt});

  AttendancePeriod.fromJson(Json json)
    : id = json.str('id'),
      entryAt = json.dateOrNull('entry_at'),
      exitAt = json.dateOrNull('exit_at');

  final String id;
  final DateTime? entryAt;
  final DateTime? exitAt;
}

class AttendanceFix {
  const AttendanceFix({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime capturedAt;
}

class AttendanceResult {
  AttendanceResult.fromJson(Json json)
    : accepted = json.flag('accepted'),
      message = json.str('message'),
      reason = json.strOrNull('reason'),
      markedAt = json.dateOrNull('marked_at');

  final bool accepted;
  final String message;
  final String? reason;
  final DateTime? markedAt;
}

class AttendanceApi {
  AttendanceApi(this._api);

  final ApiClient _api;

  Future<AttendanceStatus> status() async => AttendanceStatus.fromJson(
    (await _api.get(ApiPaths.attendance)).obj('data'),
  );

  Future<PagedResult<AttendancePeriod>> periods(int page) async =>
      PagedResult.fromJson(
        await _api.get(ApiPaths.attendancePeriods, query: {'page': page}),
        AttendancePeriod.fromJson,
      );

  Future<void> configure(double latitude, double longitude) async {
    await _api.put(
      ApiPaths.attendanceSite,
      body: {'latitude': latitude, 'longitude': longitude},
    );
  }

  Future<AttendanceResult> mark({
    required AttendanceKind kind,
    required AttendanceFix fix,
    required String key,
    String? previousMarkId,
  }) async {
    final body = await _api.post(
      ApiPaths.attendance,
      idempotencyKey: key,
      body: {
        'kind': kind.name,
        'previous_mark_id': previousMarkId,
        'latitude': fix.latitude,
        'longitude': fix.longitude,
        'accuracy_m': fix.accuracy,
        'captured_at': fix.capturedAt.toUtc().toIso8601String(),
      },
    );
    return AttendanceResult.fromJson(body.obj('data'));
  }
}
