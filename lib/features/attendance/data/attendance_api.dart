import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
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
      exitAt = json.dateOrNull('exit_at');

  final String date;
  final String? site;
  final bool canConfigure;
  final int radius;
  final int maxAccuracy;
  final Json? center;
  final DateTime? entryAt;
  final DateTime? exitAt;

  AttendanceKind? get nextKind {
    if (site == null || exitAt != null) return null;
    return entryAt == null ? AttendanceKind.entry : AttendanceKind.exit;
  }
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
  }) async {
    final body = await _api.post(
      ApiPaths.attendance,
      idempotencyKey: key,
      body: {
        'kind': kind.name,
        'latitude': fix.latitude,
        'longitude': fix.longitude,
        'accuracy_m': fix.accuracy,
        'captured_at': fix.capturedAt.toUtc().toIso8601String(),
      },
    );
    return AttendanceResult.fromJson(body.obj('data'));
  }
}
