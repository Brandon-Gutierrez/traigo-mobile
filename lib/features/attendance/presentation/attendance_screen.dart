import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../app/role_navigation.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../auth/application/session_controller.dart';
import '../data/attendance_api.dart';
import '../data/attendance_location.dart';
import 'attendance_site_editor.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  bool _busy = false;
  String? _message;
  LocationIssue? _locationIssue;
  final _retryKeys = <(String, AttendanceKind), String>{};

  Future<void> _refresh() async {
    ref.invalidate(attendanceStatusProvider);
    await ref.read(attendanceStatusProvider.future);
  }

  Future<void> _mark(AttendanceStatus status, AttendanceKind kind) async {
    if (_busy) return;
    final memberId = ref.read(sessionMemberIdProvider);
    if (memberId == null) return;
    final intent = (status.date, kind);
    final key = _retryKeys[intent] ?? const Uuid().v4();
    setState(() {
      _busy = true;
      _message = null;
      _locationIssue = null;
    });

    try {
      final fix = await ref.read(attendanceLocationProvider)();
      if (!mounted || ref.read(sessionMemberIdProvider) != memberId) {
        return;
      }
      _retryKeys[intent] = key;
      final result = await ref
          .read(attendanceApiProvider)
          .mark(kind: kind, fix: fix, key: key);
      _retryKeys.remove(intent);
      if (!mounted) return;
      setState(() {
        _message = result.markedAt == null
            ? result.message
            : '${result.message} ${_clock(result.markedAt!)}';
      });
      ref.invalidate(attendanceStatusProvider);
    } on LocationIssue catch (issue) {
      if (mounted) {
        setState(() {
          _locationIssue = issue;
          _message = issue.message;
        });
      }
    } catch (error) {
      if (error is ValidationException ||
          error is ConflictException ||
          error is NotFoundException) {
        _retryKeys.remove(intent);
      }
      if (mounted) setState(() => _message = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _clock(DateTime date) =>
      DateFormat('HH:mm')
          .format(date.toUtc().subtract(const Duration(hours: 4)));

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(appConfigProvider).isDemo;
    final state = demo ? null : ref.watch(attendanceStatusProvider);

    return Scaffold(
      body: RefreshablePage(
        onRefresh: demo ? () async {} : _refresh,
        children: [
          BackLink(
            'la pantalla anterior',
            onTap: () {
              final router = GoRouter.of(context);
              if (router.canPop()) {
                router.pop();
              } else {
                final member = ref
                    .read(sessionControllerProvider)
                    .value
                    ?.member;
                if (member != null) router.go(startRouteFor(member.role));
              }
            },
          ),
          const PageTitle(
            'Asistencia',
            subtitle: 'Entrada y salida · Hora de Bolivia',
          ),
          const SizedBox(height: 12),
          if (demo)
            const Text(
              'La asistencia está disponible al conectarte al servidor.',
            )
          else ...[
            const Text(
              'Usamos tu ubicación solo cuando pulsas para marcar. '
              'El servidor comprueba el rango de la sede y guarda el resultado, '
              'sin guardar las coordenadas de tu teléfono.',
            ),
            if (_busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_message case final message?) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(message)),
              if (_locationIssue == LocationIssue.settings)
                TextButton(
                  onPressed: Geolocator.openAppSettings,
                  child: const Text('Abrir ajustes de la app'),
                ),
              if (_locationIssue == LocationIssue.disabled)
                TextButton(
                  onPressed: Geolocator.openLocationSettings,
                  child: const Text('Abrir ajustes de ubicación'),
                ),
            ],
            const SizedBox(height: 20),
            ...state!.when(
              data: (status) => status == null ? const [] : [_day(status)],
              error: (error, _) => [
                ErrorPanel(
                  message: errorMessage(error),
                  onRetry: () => ref.invalidate(attendanceStatusProvider),
                ),
              ],
              loading: () => const [LinearProgressIndicator()],
            ),
          ],
        ],
      ),
    );
  }

  Widget _day(AttendanceStatus status) {
    final kind = status.nextKind;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(status.site ?? 'Sede principal'),
        if (status.site == null)
          const Text('Jimena o Miguel todavía deben configurar la sede.')
        else
          Text(
            'Radio: ${status.radius} m · Margen GPS: hasta ${status.maxAccuracy} m',
          ),
        LeaderRow(
          'Entrada',
          status.entryAt == null ? '—' : _clock(status.entryAt!),
        ),
        LeaderRow(
          'Salida',
          status.exitAt == null ? '—' : _clock(status.exitAt!),
        ),
        if (kind != null) ...[
          const SizedBox(height: 8),
          CutButton(
            label: kind == AttendanceKind.entry
                ? 'Marcar entrada'
                : 'Marcar salida',
            onPressed: _busy ? null : () => _mark(status, kind),
          ),
        ],
        if (status.canConfigure) ...[
          const SizedBox(height: 18),
          const SectionHeader('Configuración'),
          CutButton(
            label: 'Configurar sede',
            onPressed: _busy ? null : () => _configure(status),
          ),
        ],
        const SizedBox(height: 18),
      ],
    );
  }

  Future<void> _configure(AttendanceStatus status) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AttendanceSiteEditor(status: status)),
    );
    if (saved == true && mounted) {
      setState(() => _message = 'La ubicación de la sede se actualizó.');
      ref.invalidate(attendanceStatusProvider);
    }
  }
}
