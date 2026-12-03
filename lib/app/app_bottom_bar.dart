import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/chamfer.dart';
import 'role_navigation.dart';

/// Barra inferior del diseño: la acción principal del rol va al centro, en un
/// bloque violeta elevado. La pestaña activa se reconoce por el cian.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.items,
    required this.currentBranch,
    required this.onSelected,
    this.pendingCount,
  });

  final List<NavItem> items;
  final int currentBranch;
  final ValueChanged<NavItem> onSelected;

  /// Cosas por revisar (solo Jimena).
  final int? pendingCount;

  static const height = 63.0;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      color: AppColors.bg,
      child: SizedBox(
        height: height,
        // La barra no crece con la letra del sistema más allá de lo que cabe.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.35,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in items)
                  Expanded(
                    child: _BarItem(
                      item: item,
                      selected: item.branch == currentBranch,
                      count: item.showsPending ? pendingCount : null,
                      onTap: () => onSelected(item),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.item,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final NavItem item;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  /// Alto reservado al ícono; el bloque central es más alto y sobresale.
  static const _iconSlot = 30.0;
  static const _centralSize = 36.0;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    final hasCount = count != null && count > 0;

    return Semantics(
      button: true,
      selected: selected,
      label: hasCount ? '${item.label}, $count por revisar' : item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          focusColor: AppColors.weekSurface,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SizedBox(
                  height: _iconSlot,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      if (item.central) _central() else _plain(),
                      if (hasCount)
                        Positioned(
                          top: -2,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Transform.translate(
                              offset: const Offset(17, 0),
                              child: _Badge(count),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: AppText.body(
                      11.5,
                      selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? AppColors.ink : AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _plain() {
    final icon = SizedBox(
      width: 36,
      height: 29,
      child: Icon(item.icon, size: 21, color: AppColors.ink),
    );
    return Align(
      alignment: Alignment.center,
      child: selected
          ? ClipPath(
              clipper: const ChamferClipper(cut: 10),
              child: ColoredBox(color: AppColors.cyan, child: icon),
            )
          : icon,
    );
  }

  Widget _central() {
    return Positioned(
      bottom: 0,
      width: _centralSize,
      height: _centralSize,
      child: ClipPath(
        clipper: const ChamferClipper(cut: 10),
        child: ColoredBox(
          color: AppColors.violet,
          child: Icon(
            item.icon,
            size: 22,
            color: selected ? AppColors.cyan : AppColors.bg,
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: const BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.all(Radius.circular(9)),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          count > 99 ? '99+' : '$count',
          textScaler: TextScaler.noScaling,
          style: AppText.mono(11, weight: FontWeight.w700, color: AppColors.bg),
        ),
      ),
    );
  }
}
