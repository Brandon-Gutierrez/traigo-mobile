import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../app/role_navigation.dart';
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
import 'attendance_site_editor.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  String? _progress;
  String? _message;
  LocationIssue? _locationIssue;
  int _historyPages = 1;
  final _retryKeys = <(String?, AttendanceKind), String>{};

  bool get _busy => _progress != null;

  Future<void> _refresh() async {
    if (_historyPages != 1) setState(() => _historyPages = 1);
    ref.invalidate(attendanceStatusProvider);
    ref.invalidate(attendanceHistoryProvider);
    await ref.read(attendanceStatusProvider.future);
  }

  Future<void> _mark(AttendanceStatus status, AttendanceKind kind) async {
    if (_busy) return;
    final memberId = ref.read(sessionMemberIdProvider);
    if (memberId == null) return;
    final intent = (status.lastMarkId, kind);
    final key = _retryKeys[intent] ?? const Uuid().v4();
    setState(() {
      _progress = 'Obteniendo ubicación…';
      _message = null;
      _locationIssue = null;
    });

    try {
      final fix = await ref.read(attendanceLocationProvider)();
      if (!mounted || ref.read(sessionMemberIdProvider) != memberId) {
        return;
      }
      _retryKeys[intent] = key;
      setState(() => _progress = 'Verificando ubicación…');
      final result = await ref
          .read(attendanceApiProvider)
          .mark(kind: kind, fix: fix, key: key, previousMarkId: status.lastMarkId);
      _retryKeys.remove(intent);
      if (!mounted) return;
      setState(() {
        _message = result.markedAt == null
            ? result.message
            : '${result.message} ${_clock(result.markedAt!)}';
      });
      if (result.accepted) {
        setState(() => _historyPages = 1);
        ref.invalidate(attendanceStatusProvider);
        ref.invalidate(attendanceHistoryProvider);
      }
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
      if (mounted && error is ConflictException) {
        ref.invalidate(attendanceStatusProvider);
        ref.invalidate(attendanceHistoryProvider);
      }
      if (mounted) setState(() => _message = errorMessage(error));
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  static DateTime _boliviaTime(DateTime date) =>
      date.toUtc().subtract(const Duration(hours: 4));

  static String _clock(DateTime date) => DateFormat('HH:mm').format(_boliviaTime(date));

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
            if (_message case final message?) ...[
              Semantics(liveRegion: true, child: Text(message)),
              const SizedBox(height: 8),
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
            ...state!.when(
              data: (status) => status == null ? const [] : [_day(status, refreshing: state.isLoading)],
              error: (error, _) => [
                ErrorPanel(
                  message: errorMessage(error),
                  onRetry: () => ref.invalidate(attendanceStatusProvider),
                ),
              ],
              loading: () => const [LinearProgressIndicator()],
            ),
            const SizedBox(height: 18),
            const SectionHeader('Mi historial'),
            ..._history(),
          ],
        ],
      ),
    );
  }

  Widget _day(AttendanceStatus status, {required bool refreshing}) {
    final kind = status.nextKind;
    final active = status.activeEntryAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChamferBox(
          color: AppColors.alt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(status.site ?? 'Sede principal'),
              Text(
                active != null ? 'Entrada activa' : 'Sin entrada activa',
                style: AppText.display(24),
              ),
              if (active != null)
                Text('Desde ${_dateLabel(_boliviaTime(active))} a las ${_clock(active)}'),
              if (status.site == null)
                const Text('Jimena o Miguel deben guardar la ubicación de la sede.'),
              if (status.entryAt != null) LeaderRow('Última entrada de hoy', _clock(status.entryAt!)),
              if (status.exitAt != null) LeaderRow('Última salida de hoy', _clock(status.exitAt!)),
            ],
          ),
        ),
        if (kind != null) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: CutButton(
              label: _progress ?? (kind == AttendanceKind.entry ? 'Marcar entrada' : 'Marcar salida'),
              busy: _busy,
              onPressed: _busy || refreshing ? null : () => _mark(status, kind),
            ),
          ),
          const SizedBox(height: 5),
          const Text('La app verifica tu ubicación al marcar.'),
        ],
        if (status.canConfigure) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink('Configurar sede', onTap: () {
              if (!_busy) _configure(status);
            }),
          ),
        ],
      ],
    );
  }

  List<Widget> _history() => [
    for (var page = 1; page <= _historyPages; page++)
      ...ref.watch(attendanceHistoryProvider(page)).when(
        data: (data) => [
          if (page == 1 && data.items.isEmpty) const Text('Aún no tienes marcaciones.'),
          for (final mark in data.items)
            LeaderRow(
              mark.kind == AttendanceKind.entry ? 'Entrada' : 'Salida',
              '${_dateLabel(DateTime.parse(mark.date))} · ${_clock(mark.markedAt)}',
            ),
          if (page == _historyPages && data.hasMore)
            TextLink('Ver marcaciones anteriores', onTap: () => setState(() => _historyPages++)),
        ],
        error: (error, _) => [
          ErrorPanel(message: errorMessage(error), onRetry: () => ref.invalidate(attendanceHistoryProvider(page))),
        ],
        loading: () => const [LinearProgressIndicator()],
      ),
  ];

  static String _dateLabel(DateTime date) => DateFormat('dd/MM/yyyy').format(date);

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
