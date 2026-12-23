import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/notifications/state/notification_provider.dart';
import 'bottom_navigation.dart';
import 'state/navigation_shell_provider.dart';
import 'tab_navigation_coordinator.dart';

class MainNavigationShell extends ConsumerStatefulWidget {
  const MainNavigationShell({
    super.key,
    required this.homeTab,
    required this.eventsTab,
    required this.pointsTab,
    required this.profileTab,
    this.initialIndex = 0,
    required this.onQrTap,
    required this.tabNavigationCoordinator,
  });

  final Widget homeTab;
  final Widget eventsTab;
  final Widget pointsTab;
  final Widget profileTab;
  final int initialIndex;
  final VoidCallback onQrTap;
  final AppShellTabNavigationCoordinator tabNavigationCoordinator;

  @override
  ConsumerState<MainNavigationShell> createState() =>
      _MainNavigationShellState();
}

class _MainNavigationShellState extends ConsumerState<MainNavigationShell> {
  static const _tabs = <BottomNavigationTabItem>[
    BottomNavigationTabItem(
      label: 'Trang chủ',
      activeIcon: Icons.home_rounded,
      inactiveIcon: Icons.home_outlined,
    ),
    BottomNavigationTabItem(
      label: 'Sự kiện',
      activeIcon: Icons.event_rounded,
      inactiveIcon: Icons.event_outlined,
    ),
    BottomNavigationTabItem(
      label: 'Điểm số',
      activeIcon: Icons.stars_rounded,
      inactiveIcon: Icons.stars_outlined,
    ),
    BottomNavigationTabItem(
      label: 'Hồ sơ',
      activeIcon: Icons.person_rounded,
      inactiveIcon: Icons.person_outlined,
    ),
  ];

  NavigationShellTab? _pendingInitialTab;
  int _initialTabSyncToken = 0;

  @override
  void initState() {
    super.initState();
    _queueInitialTabSync(widget.initialIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(notificationUnreadSyncControllerProvider).syncUnreadCount();
    });
  }

  @override
  void didUpdateWidget(covariant MainNavigationShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      _queueInitialTabSync(widget.initialIndex);
    }
  }

  void _queueInitialTabSync(int index) {
    final targetTab = navigationShellTabFromIndex(index);
    _initialTabSyncToken += 1;
    final syncToken = _initialTabSyncToken;
    _pendingInitialTab = targetTab;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || syncToken != _initialTabSyncToken) {
        return;
      }

      ref.read(navigationShellNotifierProvider.notifier).selectTab(targetTab);
      if (!mounted || _pendingInitialTab != targetTab) {
        return;
      }

      setState(() {
        _pendingInitialTab = null;
      });
    });
  }

  void _cancelPendingInitialTabSync() {
    _initialTabSyncToken += 1;
    if (_pendingInitialTab == null) {
      return;
    }

    setState(() {
      _pendingInitialTab = null;
    });
  }

  void _onSelectTab(int index) {
    _cancelPendingInitialTabSync();
    final targetTab = navigationShellTabFromIndex(index);
    final currentTab =
        _pendingInitialTab ??
        ref.read(navigationShellNotifierProvider).selectedTab;

    if (currentTab == targetTab) {
      if (widget.tabNavigationCoordinator.canPopToRootInTab(targetTab)) {
        widget.tabNavigationCoordinator.popToRootInTab(targetTab);
      }
      return;
    }

    ref.read(navigationShellNotifierProvider.notifier).selectTab(targetTab);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(notificationUnreadSyncControllerProvider);
    final providerSelectedTab = ref.watch(
      navigationShellNotifierProvider.select((state) => state.selectedTab),
    );
    final selectedTab = _pendingInitialTab ?? providerSelectedTab;
    final selectedIndex = selectedTab.index;
    final useRail = MediaQuery.sizeOf(context).width >= 900;
    final contents = IndexedStack(
      index: selectedIndex,
      sizing: StackFit.expand,
      children: [
        widget.homeTab,
        widget.eventsTab,
        widget.pointsTab,
        widget.profileTab,
      ],
    );

    return PopScope(
      canPop: selectedTab == NavigationShellTab.home,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || selectedTab == NavigationShellTab.home) {
          return;
        }

        if (widget.tabNavigationCoordinator.canPopInTab(selectedTab)) {
          widget.tabNavigationCoordinator.popInTab(selectedTab);
          return;
        }

        _cancelPendingInitialTabSync();
        ref
            .read(navigationShellNotifierProvider.notifier)
            .selectTab(NavigationShellTab.home);
      },
      child: Scaffold(
        body: Row(
          children: [
            if (useRail)
              SafeArea(
                child: NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: _onSelectTab,
                  labelType: NavigationRailLabelType.all,
                  leading: IconButton.filled(
                    tooltip: 'Quét mã điểm danh',
                    onPressed: widget.onQrTap,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                  ),
                  destinations: [
                    for (final tab in _tabs)
                      NavigationRailDestination(
                        icon: Icon(tab.inactiveIcon),
                        selectedIcon: Icon(tab.activeIcon),
                        label: Text(tab.label),
                      ),
                  ],
                ),
              ),
            Expanded(
              key: const ValueKey('tab-content'),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: contents,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: useRail
            ? null
            : UniYouthBottomNavigation(
                tabs: _tabs,
                selectedIndex: selectedIndex,
                onSelectTab: _onSelectTab,
                onScanTap: widget.onQrTap,
              ),
      ),
    );
  }
}
