import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../shared/uniyouth_motion.dart';

import '../shared/uniyouth_theme.dart';

class BottomNavigationTabItem {
  const BottomNavigationTabItem({
    required this.label,
    required this.activeIcon,
    required this.inactiveIcon,
  });

  final String label;
  final IconData activeIcon;
  final IconData inactiveIcon;
}

class UniYouthBottomNavigation extends StatelessWidget {
  const UniYouthBottomNavigation({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelectTab,
    required this.onScanTap,
  }) : assert(tabs.length == 4, 'Bottom navigation requires exactly 4 tabs.');

  final List<BottomNavigationTabItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onScanTap;

  @override
  Widget build(BuildContext context) {
    Widget tab(int index) => Expanded(
      child: _BottomNavigationTabButton(
        tab: tabs[index],
        isSelected: selectedIndex == index,
        onTap: () {
          HapticFeedback.selectionClick();
          onSelectTab(index);
        },
      ),
    );
    return Material(
      color: UniYouthTheme.canvas,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(8, 2, 8, 5),
        child: Material(
          color: Colors.white,
          elevation: 3,
          shadowColor: UniYouthTheme.ink.withValues(alpha: .12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: UniYouthTheme.line),
          ),
          child: SizedBox(
            height: 41 + MediaQuery.textScalerOf(context).scale(13) * 2,
            child: Row(
              children: [
                tab(0),
                tab(1),
                SizedBox(
                  width: 54,
                  child: IconButton.filled(
                    tooltip: 'Quét mã điểm danh',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      onScanTap();
                    },
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                  ),
                ),
                tab(2),
                tab(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavigationTabButton extends StatelessWidget {
  const _BottomNavigationTabButton({
    required this.tab,
    required this.isSelected,
    required this.onTap,
  });

  final BottomNavigationTabItem tab;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.labelSmall;
    final duration = UniYouthMotion.respect(context, UniYouthMotion.component);
    return Semantics(
      selected: isSelected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: duration,
                curve: UniYouthMotion.enterCurve,
                padding: EdgeInsets.symmetric(
                  horizontal: isSelected ? 11 : 5,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? UniYouthTheme.lilacSurface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: AnimatedSwitcher(
                  duration: duration,
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    isSelected ? tab.activeIcon : tab.inactiveIcon,
                    key: ValueKey(
                      isSelected
                          ? 'active_${tab.label}'
                          : 'inactive_${tab.label}',
                    ),
                    color: isSelected
                        ? UniYouthTheme.violet
                        : UniYouthTheme.muted,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: duration,
                style: (textStyle ?? const TextStyle()).copyWith(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                  color: isSelected
                      ? UniYouthTheme.primary
                      : UniYouthTheme.muted,
                ),
                child: Text(
                  tab.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
