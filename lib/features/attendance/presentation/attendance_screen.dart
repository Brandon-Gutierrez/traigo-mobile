import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/role_navigation.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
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
import 'attendance_site_editor.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  String? _progress;
  (MarkKind, String)? _feedback;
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
      _feedback = null;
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
          .mark(
            kind: kind,
            fix: fix,
            key: key,
            previousMarkId: status.lastMarkId,
          );
      _retryKeys.remove(intent);
      if (!mounted) return;
      setState(() {
        final markedAt = result.markedAt;
        _feedback = (
          result.accepted ? MarkKind.ok : MarkKind.bad,
          markedAt == null
              ? result.message
              : '${result.message} ${_clock(markedAt)}',
        );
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
          _feedback = (MarkKind.bad, issue.message);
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
      if (mounted) {
        setState(() => _feedback = (MarkKind.bad, errorMessage(error)));
      }
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  static DateTime _boliviaTime(DateTime date) =>
      date.toUtc().subtract(const Duration(hours: 4));

  static String _clock(DateTime date) =>
      DateFormat('HH:mm').format(_boliviaTime(date));

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(appConfigProvider).isDemo;
    final state = demo ? null : ref.watch(attendanceStatusProvider);

    return Scaffold(
      body: RefreshablePage(
        onRefresh: demo ? () async {} : _refresh,
        children: [
          BackLink(
            null,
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
          const PageTitle('Asistencia', subtitle: 'Hora de Bolivia'),
          const SizedBox(height: 12),
          if (demo)
            const Text(
              'La asistencia está disponible al conectarte al servidor.',
            )
          else ...[
            if (_feedback case (final mark, final message)) ...[
              Semantics(
                liveRegion: true,
                child: ChamferBox(
                  color: mark == MarkKind.ok
                      ? AppColors.commissionSurface
                      : AppColors.alt,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: StatusMark(mark, message),
                ),
              ),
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
              data: (status) => status == null
                  ? const []
                  : [_day(status, refreshing: state.isLoading)],
              error: (error, _) => [
                ErrorPanel(
                  message: errorMessage(error),
                  onRetry: () => ref.invalidate(attendanceStatusProvider),
                ),
              ],
              loading: () => const [LinearProgressIndicator()],
            ),
            const SizedBox(height: 18),
            const SectionHeader(
              'Mi historial',
              icon: Icons.history,
              iconColor: AppColors.ink,
            ),
            ..._history(),
          ],
        ],
      ),
    );
  }

  Widget _day(AttendanceStatus status, {required bool refreshing}) {
    final kind = status.nextKind;
    final active = status.activeEntryAt;
    final site = status.site;
    final entry = status.entryAt;
    final exit = status.exitAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChamferBox(
          color: site == null ? AppColors.alt : AppColors.cyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                site ?? 'Sede principal',
                icon: Icons.location_on_outlined,
                iconColor: AppColors.ink,
                showRule: false,
              ),
              Text(
                site == null
                    ? 'Sede sin configurar'
                    : (active != null
                          ? 'Entrada activa'
                          : 'Sin entrada activa'),
                style: AppText.display(26),
              ),
              if (active != null) ...[
                const SizedBox(height: 3),
                Text(
                  'Desde ${_dateLabel(_boliviaTime(active))} a las ${_clock(active)}',
                ),
              ],
              if (site == null)
                const Text(
                  'Jimena o Miguel pueden fijar la ubicación de la sede.',
                ),
            ],
          ),
        ),
        if (kind != null) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: CutButton(
              label:
                  _progress ??
                  (kind == AttendanceKind.entry
                      ? 'Marcar entrada'
                      : 'Marcar salida'),
              icon: _attendanceIcon(kind),
              fontSize: 17,
              busy: _busy,
              onPressed: _busy || refreshing ? null : () => _mark(status, kind),
            ),
          ),
          const SizedBox(height: 5),
          const Text('La app verifica tu ubicación al marcar.'),
        ],
        if (entry != null || exit != null) ...[
          const SizedBox(height: 10),
          ChamferBox(
            color: AppColors.weekSurface,
            accent: AppColors.violet,
            padding: const EdgeInsets.fromLTRB(13, 5, 12, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  'Hoy',
                  icon: Icons.today_outlined,
                  showRule: false,
                ),
                if (entry != null) LeaderRow('Última entrada', _clock(entry)),
                if (exit != null) LeaderRow('Última salida', _clock(exit)),
              ],
            ),
          ),
        ],
        if (status.canConfigure) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(
              'Configurar sede',
              icon: Icons.chevron_right,
              onTap: () {
                if (!_busy) _configure(status);
              },
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _history() => [
    for (var page = 1; page <= _historyPages; page++)
      ...ref
          .watch(attendanceHistoryProvider(page))
          .when(
            data: (data) => [
              if (page == 1 && data.items.isEmpty)
                const Text('Aún no tienes marcaciones.'),
              for (final mark in data.items)
                _AttendanceHistoryRow(
                  kind: mark.kind,
                  date: _dateLabel(DateTime.parse(mark.date)),
                  time: _clock(mark.markedAt),
                ),
              if (page == _historyPages && data.hasMore)
                TextLink(
                  'Ver marcaciones anteriores',
                  onTap: () => setState(() => _historyPages++),
                ),
            ],
            error: (error, _) => [
              ErrorPanel(
                message: errorMessage(error),
                onRetry: () => ref.invalidate(attendanceHistoryProvider(page)),
              ),
            ],
            loading: () => const [LinearProgressIndicator()],
          ),
  ];

  static String _dateLabel(DateTime date) =>
      DateFormat('dd/MM/yyyy').format(date);

  Future<void> _configure(AttendanceStatus status) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AttendanceSiteEditor(status: status)),
    );
    if (saved == true && mounted) {
      setState(
        () => _feedback = (MarkKind.ok, 'Ubicación de la sede actualizada.'),
      );
      ref.invalidate(attendanceStatusProvider);
    }
  }
}

IconData _attendanceIcon(AttendanceKind kind) =>
    kind == AttendanceKind.entry ? Icons.login : Icons.logout;

class _AttendanceHistoryRow extends StatelessWidget {
  const _AttendanceHistoryRow({
    required this.kind,
    required this.date,
    required this.time,
  });

  final AttendanceKind kind;
  final String date;
  final String time;

  @override
  Widget build(BuildContext context) {
    final entry = kind == AttendanceKind.entry;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.rule)),
      ),
      child: Row(
        children: [
          ChamferBox(
            color: entry
                ? AppColors.commissionSurface
                : AppColors.receiptSurface,
            cut: 7,
            padding: const EdgeInsets.all(8),
            child: Icon(
              _attendanceIcon(kind),
              size: 17,
              color: entry ? AppColors.commissionInk : AppColors.ink,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry ? 'Entrada' : 'Salida',
                  style: AppText.body(15, FontWeight.w600),
                ),
                Text(
                  date,
                  style: AppText.body(
                    12,
                    FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(time, style: AppText.mono(14, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}
