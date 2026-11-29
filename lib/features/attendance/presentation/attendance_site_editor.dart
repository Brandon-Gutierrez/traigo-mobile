import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../auth/application/session_controller.dart';
import '../data/attendance_api.dart';
import '../data/attendance_location.dart';

class AttendanceSiteEditor extends ConsumerStatefulWidget {
  const AttendanceSiteEditor({super.key, required this.status});

  final AttendanceStatus status;

  @override
  ConsumerState<AttendanceSiteEditor> createState() =>
      _AttendanceSiteEditorState();
}

enum _SiteAction { locate, save }

class _AttendanceSiteEditorState extends ConsumerState<AttendanceSiteEditor> {
  final _map = MapController();
  static const _tiles = String.fromEnvironment(
    'ATTENDANCE_MAP_TILES',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  LatLng? _point;
  _SiteAction? _action;
  String? _error;
  bool get _busy => _action != null;

  @override
  void initState() {
    super.initState();
    if (widget.status.center case final point?) {
      _point = LatLng(
        (point['latitude'] as num).toDouble(),
        (point['longitude'] as num).toDouble(),
      );
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _usePosition() async {
    setState(() {
      _action = _SiteAction.locate;
      _error = null;
    });
    try {
      final fix = await ref.read(attendanceLocationProvider)();
      if (!mounted) return;
      if (fix.accuracy > widget.status.maxAccuracy) {
        setState(
          () => _error = 'La ubicación es imprecisa. Elige el punto en el mapa o vuelve a intentar.',
        );
        return;
      }
      final point = LatLng(fix.latitude, fix.longitude);
      setState(() => _point = point);
      _map.move(point, 18);
    } on LocationIssue catch (issue) {
      if (mounted) setState(() => _error = issue.message);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  Future<void> _save() async {
    final point = _point;
    if (point == null) return;
    setState(() {
      _action = _SiteAction.save;
      _error = null;
    });
    try {
      await ref
          .read(attendanceApiProvider)
          .configure(point.latitude, point.longitude);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    if (ref.watch(sessionMemberIdProvider) == null) {
      return const Scaffold(
        body: SafeArea(child: Center(child: Text('Ingresa de nuevo.'))),
      );
    }
    return Scaffold(
      body: RefreshablePage(
        onRefresh: () async {},
        children: [
          BackLink('Asistencia', onTap: () => Navigator.of(context).pop()),
          const PageTitle('Ubicación de la sede'),
          const SizedBox(height: 4),
          Text(
            'Toca el mapa o usa tu ubicación.',
            style: AppText.body(14, FontWeight.w400, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          ChamferBox(
            color: AppColors.receiptSurface,
            padding: EdgeInsets.zero,
            child: SizedBox(
              height: 300,
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: point ?? const LatLng(-16.8, -64.7),
                  initialZoom: point == null ? 6 : 18,
                  onTap: (_, selected) {
                    if (!_busy) {
                      setState(() {
                        _point = selected;
                        _error = null;
                      });
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: _tiles,
                    userAgentPackageName: 'com.traigo.equipo',
                    maxNativeZoom: 19,
                  ),
                  if (point != null)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: point,
                          radius: widget.status.radius.toDouble(),
                          useRadiusInMeter: true,
                          color: AppColors.violet.withValues(alpha: .22),
                          borderColor: AppColors.violet,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  if (point != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          child: const Icon(
                            Icons.location_on,
                            color: AppColors.violet,
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                  const SimpleAttributionWidget(
                    source: Text('© OpenStreetMap contributors'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (point != null) ...[
            const StatusMark(MarkKind.ok, 'Punto seleccionado'),
            const SizedBox(height: 8),
          ],
          CutButton(
            label: _action == _SiteAction.locate
                ? 'Obteniendo ubicación…'
                : 'Usar mi ubicación',
            icon: Icons.my_location,
            onPressed: _busy ? null : _usePosition,
            busy: _action == _SiteAction.locate,
            color: AppColors.receiptSurface,
            foreground: AppColors.ink,
            fontSize: 16,
          ),
          const SizedBox(height: 8),
          if (_error case final error?)
            Semantics(liveRegion: true, child: StatusMark(MarkKind.bad, error)),
          CutButton(
            label: _action == _SiteAction.save ? 'Guardando…' : 'Guardar sede',
            icon: Icons.check_rounded,
            fontSize: 17,
            busy: _action == _SiteAction.save,
            onPressed: _busy || point == null ? null : _save,
          ),
        ],
      ),
    );
  }
}
