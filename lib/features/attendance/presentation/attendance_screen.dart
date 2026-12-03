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
import '../../../core/ui/skeleton_block.dart';
import '../../auth/application/session_controller.dart';
import '../../orders/presentation/order_widgets.dart' show weekdayDate;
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
  ({String member, String? previous, AttendanceKind kind, String key})? _retry;

  bool get _busy => _progress != null;

  Future<void> _refresh() async {
    _reload();
    await ref.read(attendanceStatusProvider.future);
  }

  void _reload() {
    if (_historyPages != 1) setState(() => _historyPages = 1);
    ref.invalidate(attendanceStatusProvider);
    ref.invalidate(attendancePeriodsProvider);
  }

  Future<void> _mark(AttendanceStatus status, AttendanceKind kind) async {
    if (_busy) return;
    final member = ref.read(sessionMemberIdProvider);
    if (member == null) return;
    bool sameSession() =>
        mounted && ref.read(sessionMemberIdProvider) == member;

    final previous = status.lastMarkId;
    final retry = _retry;
    final key =
        retry != null &&
            retry.member == member &&
            retry.previous == previous &&
            retry.kind == kind
        ? retry.key
        : const Uuid().v4();
    setState(() {
      _progress = 'Obteniendo ubicación…';
      _feedback = null;
      _locationIssue = null;
    });

    try {
      final fix = await ref.read(attendanceLocationProvider)();
      if (!sameSession()) return;
      _retry = (member: member, previous: previous, kind: kind, key: key);
      setState(() => _progress = 'Verificando ubicación…');
      final result = await ref
          .read(attendanceApiProvider)
          .mark(kind: kind, fix: fix, key: key, previousMarkId: previous);
      _retry = null;
      if (!sameSession()) return;
      final markedAt = result.markedAt;
      final label = kind == AttendanceKind.entry ? 'Entrada' : 'Salida';
      setState(
        () => _feedback = (
          result.accepted ? MarkKind.ok : MarkKind.bad,
          markedAt == null
              ? result.message
              : '$label registrada a las ${_clock(markedAt)}',
        ),
      );
      if (result.accepted ||
          const {
            'entry_required',
            'exit_required',
            'site_unconfigured',
          }.contains(result.reason)) {
        _reload();
      }
    } on LocationIssue catch (issue) {
      if (sameSession()) {
        setState(() {
          _locationIssue = issue;
          _feedback = (MarkKind.bad, issue.message);
        });
      }
    } catch (error) {
      if (error is ValidationException ||
          error is ConflictException ||
          error is NotFoundException) {
        _retry = null;
      }
      if (!sameSession()) return;
      setState(() => _feedback = (MarkKind.bad, errorMessage(error)));
      if (error is ConflictException) _reload();
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  void _goBack(BuildContext context) {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else if (ref.read(sessionControllerProvider).value?.member
        case final member?) {
      router.go(startRouteFor(member.role));
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(appConfigProvider).isDemo;
    final state = demo ? null : ref.watch(attendanceStatusProvider);

    return Scaffold(
      body: RefreshablePage(
        onRefresh: demo ? () async {} : _refresh,
        children: [
          BackLink(null, onTap: () => _goBack(context)),
          const PageTitle('Asistencia'),
          const SizedBox(height: 12),
          if (state == null)
            const ChamferBox(
              color: AppColors.receiptSurface,
              child: IconStatus(
                MarkKind.pending,
                'Conéctate al servidor para marcar.',
              ),
            )
          else ...[
            ...state.when(
              data: (status) => status == null
                  ? const []
                  : _content(status, refreshing: state.isLoading),
              error: (error, _) => [
                ErrorPanel(
                  message: errorMessage(error),
                  onRetry: () => ref.invalidate(attendanceStatusProvider),
                ),
              ],
              loading: () => const [SkeletonBlock(height: 150)],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _content(AttendanceStatus status, {required bool refreshing}) {
    final kind = status.nextKind;
    final activeAt = status.activeEntryAt;
    final activeId = status.activeEntryId;
    final site = status.site;
    final feedback = _feedback;
    return [
      ChamferBox(
        color: site == null ? AppColors.receiptSurface : AppColors.cyan,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              site ?? 'Sede principal',
              icon: Icons.location_on_outlined,
              iconColor: AppColors.ink,
              showRule: false,
            ),
            const SizedBox(height: 5),
            IconStatus(
              activeAt == null ? MarkKind.pending : MarkKind.ok,
              site == null
                  ? 'Sede sin configurar'
                  : activeAt == null
                  ? 'Sin entrada activa'
                  : 'Entrada registrada',
              icon: site == null ? Icons.location_off_outlined : null,
            ),
            if (kind != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: CutButton(
                  label:
                      _progress ??
                      (kind == AttendanceKind.entry
                          ? 'Marcar entrada'
                          : 'Marcar salida'),
                  icon: kind == AttendanceKind.entry
                      ? Icons.login
                      : Icons.logout,
                  fontSize: 17,
                  busy: _busy,
                  onPressed: _busy || refreshing
                      ? null
                      : () => _mark(status, kind),
                ),
              ),
            ],
          ],
        ),
      ),
      if (feedback case (final kind, final message)) ...[
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: ChamferBox(
            color: kind == MarkKind.ok
                ? AppColors.commissionSurface
                : AppColors.alt,
            child: IconStatus(kind, message),
          ),
        ),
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
      if (activeAt != null && activeId != null) ...[
        const SizedBox(height: 12),
        _PeriodCard(
          AttendancePeriod(id: activeId, entryAt: activeAt),
          active: true,
        ),
      ],
      if (status.canConfigure) ...[
        const SizedBox(height: 12),
        ChamferBox(
          color: AppColors.alt,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
          child: TextButton.icon(
            onPressed: _busy || refreshing ? null : () => _configure(status),
            icon: const Icon(Icons.edit_location_alt_outlined),
            label: const Text('Configurar sede'),
            style: TextButton.styleFrom(
              alignment: AlignmentDirectional.centerStart,
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
      const SectionHeader('Mi historial', icon: Icons.history, showRule: false),
      ..._history(activeId),
    ];
  }

  List<Widget> _history(String? activeId) {
    final seen = <String>{?activeId};
    return [
      for (var page = 1; page <= _historyPages; page++)
        ...ref
            .watch(attendancePeriodsProvider(page))
            .when(
              data: (data) => [
                if (page == 1 &&
                    !data.hasMore &&
                    data.items.every((item) => item.id == activeId))
                  ChamferBox(
                    color: AppColors.alt,
                    child: Text(
                      activeId == null
                          ? 'Aún no tienes marcaciones.'
                          : 'Aún no tienes marcaciones anteriores.',
                    ),
                  ),
                for (final period in data.items)
                  if (seen.add(period.id)) ...[
                    const SizedBox(height: 8),
                    _PeriodCard(period),
                  ],
                if (page == _historyPages && data.hasMore)
                  TextLink(
                    'Ver más',
                    icon: Icons.expand_more,
                    onTap: () => setState(() => _historyPages++),
                  ),
              ],
              error: (error, _) => [
                ErrorPanel(
                  message: errorMessage(error),
                  onRetry: () =>
                      ref.invalidate(attendancePeriodsProvider(page)),
                ),
              ],
              loading: () => const [SkeletonBlock(height: 100)],
            ),
    ];
  }

  Future<void> _configure(AttendanceStatus status) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AttendanceSiteEditor(status: status)),
    );
    if (saved == true && mounted) {
      setState(() {
        _locationIssue = null;
        _feedback = (MarkKind.ok, 'Ubicación de la sede actualizada.');
      });
      ref.invalidate(attendanceStatusProvider);
    }
  }
}

DateTime _boliviaTime(DateTime date) =>
    date.toUtc().subtract(const Duration(hours: 4));

String _clock(DateTime date) => DateFormat('HH:mm').format(_boliviaTime(date));

class _PeriodCard extends StatelessWidget {
  const _PeriodCard(this.period, {this.active = false});

  final AttendancePeriod period;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final entry = period.entryAt;
    final exit = period.exitAt;
    final first = _boliviaTime((entry ?? exit)!);
    final overnight =
        entry != null &&
        exit != null &&
        !DateUtils.isSameDay(first, _boliviaTime(exit));
    final elapsed = entry == null || exit == null
        ? null
        : exit.difference(entry);
    final date = weekdayDate(first);
    final title = active
        ? 'En curso'
        : '${date[0].toUpperCase()}${date.substring(1)}';
    final String status;
    final MarkKind kind;
    if (elapsed != null) {
      kind = MarkKind.ok;
      final hours = elapsed.inHours;
      final minutes = elapsed.inMinutes.remainder(60);
      final duration = hours == 0 ? '$minutes min' : '$hours h $minutes min';
      status = overnight ? '$duration · Entre dos días' : duration;
    } else if (active) {
      kind = MarkKind.pending;
      status = 'Salida por marcar';
    } else {
      kind = MarkKind.pending;
      status = entry == null
          ? 'Sin entrada registrada'
          : 'Sin salida registrada';
    }
    return ChamferBox(
      color: active ? AppColors.weekSurface : AppColors.receiptSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title,
            icon: Icons.calendar_today_outlined,
            showRule: false,
          ),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Time(label: 'Entrada', at: entry),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 19, 8, 0),
                child: Icon(
                  Icons.arrow_forward,
                  size: 17,
                  color: AppColors.violet,
                ),
              ),
              Expanded(
                child: _Time(label: 'Salida', at: exit, pending: active),
              ),
            ],
          ),
          const SizedBox(height: 9),
          IconStatus(kind, status),
        ],
      ),
    );
  }
}

class _Time extends StatelessWidget {
  const _Time({required this.label, this.at, this.pending = false});

  final String label;
  final DateTime? at;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final at = this.at;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppText.body(13, FontWeight.w500, color: AppColors.muted),
        ),
        const SizedBox(height: 2),
        Text(
          at == null ? (pending ? 'Por marcar' : 'Sin registro') : _clock(at),
          style: AppText.display(at == null ? 15 : 23),
        ),
        if (at != null)
          Text(
            DateFormat('dd/MM/yyyy').format(_boliviaTime(at)),
            style: AppText.body(12, FontWeight.w500, color: AppColors.muted),
          ),
      ],
    );
  }
}
