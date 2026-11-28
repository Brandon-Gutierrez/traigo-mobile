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

final attendanceHistoryProvider =
    FutureProvider.autoDispose.family<PagedResult<AttendanceMark>, int>((ref, page) {
      ref.watch(sessionMemberIdProvider);
      return ref.watch(attendanceApiProvider).history(page);
    });

enum AttendanceKind { entry, exit }

class AttendanceStatus {
  AttendanceStatus.fromJson(Json json)
    : date = json.str('date'),
      site = json.strOrNull('site'),
      canConfigure = json.flag('can_configure'),
      radius = json.integer('radius_m'),
      maxAccuracy = json.integer('max_accuracy_m'),
      center = json.objOrNull('center'),
      entryAt = json.dateOrNull('entry_at'),
      exitAt = json.dateOrNull('exit_at'),
      lastMarkId = json.strOrNull('last_mark_id'),
      activeEntryAt = json.dateOrNull('active_entry_at'),
      nextKind = json.containsKey('next_kind')
          ? _kind(json.strOrNull('next_kind'))
          : _legacyNextKind(json);

  final String date;
  final String? site;
  final bool canConfigure;
  final int radius;
  final int maxAccuracy;
  final Json? center;
  final DateTime? entryAt;
  final DateTime? exitAt;
  final String? lastMarkId;
  final DateTime? activeEntryAt;
  final AttendanceKind? nextKind;

  static AttendanceKind? _kind(String? kind) =>
      kind == null ? null : AttendanceKind.values.byName(kind);

  static AttendanceKind? _legacyNextKind(Json json) =>
      json['site'] == null || json['exit_at'] != null
          ? null
          : (json['entry_at'] == null ? AttendanceKind.entry : AttendanceKind.exit);
}

class AttendanceMark {
  AttendanceMark.fromJson(Json json)
      : kind = AttendanceKind.values.byName(json.str('kind')),
        date = json.str('date'),
        markedAt = json.date('marked_at');

  final AttendanceKind kind;
  final String date;
  final DateTime markedAt;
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
      markedAt = json.dateOrNull('marked_at');

  final bool accepted;
  final String message;
  final DateTime? markedAt;
}

class AttendanceApi {
  AttendanceApi(this._api);

  final ApiClient _api;

  Future<AttendanceStatus> status() async => AttendanceStatus.fromJson(
    (await _api.get(ApiPaths.attendance)).obj('data'),
  );

  Future<PagedResult<AttendanceMark>> history(int page) async => PagedResult.fromJson(
    await _api.get(ApiPaths.attendanceHistory, query: {'page': page}),
    AttendanceMark.fromJson,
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
