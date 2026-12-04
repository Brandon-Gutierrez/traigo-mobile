import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../app/role_navigation.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../application/session_controller.dart';
import 'account_header.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(sessionControllerProvider).value?.member;
    if (member == null) return const SizedBox.shrink();

    return _AccountPage(
      children: [
        BackLink(
          null,
          onTap: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(startRouteFor(member.role));
            }
          },
        ),
        const PageTitle('Mi cuenta'),
        ListTile(leading: const Icon(Icons.insights_outlined), title: const Text('Mis KPI programados'),
          subtitle: const Text('Metas y períodos asignados'), trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(AppRoutes.myKpiPlans)),
        const SizedBox(height: 16),
        ChamferBox(
          color: AppColors.weekSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(
                'Seguridad',
                icon: Icons.shield_outlined,
                showRule: false,
              ),
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.key_outlined,
                    color: AppColors.violet,
                  ),
                  title: const Text('Cambiar mi PIN'),
                  subtitle: const Text('Usa tu PIN actual'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(AppRoutes.changePin),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => confirmLogout(context, ref),
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}

class ChangePinScreen extends ConsumerStatefulWidget {
  const ChangePinScreen({super.key});

  @override
  ConsumerState<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends ConsumerState<ChangePinScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirmation = TextEditingController();
  bool _saving = false;
  bool _saved = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  bool get _complete =>
      [_current, _new, _confirmation].every((field) => field.text.length == 4);

  String? get _mismatch {
    if (!_complete) return null;
    if (_new.text != _confirmation.text) return 'Los PIN nuevos no coinciden.';
    if (_current.text == _new.text) return 'Elige un PIN distinto al actual.';
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_complete || _mismatch != null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .changePin(currentPin: _current.text, newPin: _new.text);
      if (!mounted) return;
      _current.clear();
      _new.clear();
      _confirmation.clear();
      setState(() => _saved = true);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _back() {
    if (_saving) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.account);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = _mismatch ?? _error;

    return PopScope(
      canPop: !_saving,
      child: _AccountPage(
        children: [
          BackLink('Mi cuenta', onTap: _back),
          PageTitle(_saved ? 'PIN cambiado' : 'Cambiar mi PIN'),
          const SizedBox(height: 16),
          if (_saved) ...[
            ChamferBox(
              color: AppColors.commissionSurface,
              child: Semantics(
                liveRegion: true,
                child: const Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.check_circle_outline,
                      color: AppColors.commissionInk,
                    ),
                    title: Text('Listo'),
                    subtitle: Text(
                      'Usa tu nuevo PIN la próxima vez que entres.',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            CutButton(
              label: 'Volver a mi cuenta',
              fontSize: 17,
              onPressed: _back,
            ),
          ] else ...[
            ChamferBox(
              color: AppColors.weekSurface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    'PIN de 4 números',
                    icon: Icons.lock_outline,
                    showRule: false,
                  ),
                  const SizedBox(height: 8),
                  _pinField('PIN actual', _current),
                  const SizedBox(height: 12),
                  _pinField('Nuevo PIN', _new),
                  const SizedBox(height: 12),
                  _pinField('Repítelo', _confirmation, last: true),
                ],
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 12),
              ErrorNotice(message),
            ],
            const SizedBox(height: 16),
            CutButton(
              label: _saving ? 'Guardando…' : 'Guardar PIN',
              icon: Icons.check,
              fontSize: 17,
              onPressed: _complete && _mismatch == null ? _save : null,
              busy: _saving,
            ),
          ],
        ],
      ),
    );
  }

  Widget _pinField(
    String label,
    TextEditingController controller, {
    bool last = false,
  }) {
    return TextField(
      key: ValueKey(label),
      controller: controller,
      enabled: !_saving,
      obscureText: true,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      autocorrect: false,
      keyboardType: TextInputType.number,
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      textAlign: TextAlign.center,
      style: AppText.mono(21, weight: FontWeight.w700, letterSpacing: 6),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        fillColor: AppColors.bg,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      onSubmitted: last ? (_) => _save() : null,
      onChanged: (_) => setState(() => _error = null),
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
