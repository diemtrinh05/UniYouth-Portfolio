import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/uniyouth_theme.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../domain/entities/events/event_status.dart';
import '../../../domain/usecases/attendance/get_my_history_usecase.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../app/router/app_routes.dart';
import '../../app/providers/app_provider_graph.dart';
import '../../navigation/state/navigation_shell_provider.dart';
import '../notifications/state/notification_provider.dart';
import '../../../../../domain/usecases/events/get_home_event_preview_usecase.dart';
import '../../../../../domain/usecases/profile/get_my_profile_usecase.dart';
import '../../shared/formatters/date_time_formatter.dart';
import '../../shared/mappers/event_status_ui_mapper.dart';
import 'home/state/home_dashboard_notifier.dart';
import 'home/state/home_dashboard_provider.dart';
import 'home/state/home_dashboard_state.dart';
import 'home/state/home_event_preview_notifier.dart';
import 'home/state/home_event_preview_provider.dart';
import 'home/state/home_event_preview_state.dart';

// --- Design Tokens ---
const _kBlue = UniYouthTheme.primary;
const _kBlueSky = Color(0xFF42A5F5);
const _kBlueLight = UniYouthTheme.primaryLight;
const _kCyan = UniYouthTheme.teal;
const _kTextDark = UniYouthTheme.ink;
const _kTextMid = UniYouthTheme.muted;

bool _isInsideAppShell(BuildContext context) =>
    ModalRoute.of(context)?.settings.name == AppRoutes.app;

void _openPrimaryDestinationTab({
  required BuildContext context,
  required WidgetRef ref,
  required NavigationShellTab tab,
}) {
  if (_isInsideAppShell(context)) {
    ref.read(navigationShellNotifierProvider.notifier).selectTab(tab);
    return;
  }

  Navigator.of(context).pushReplacementNamed(AppRoutes.app, arguments: tab);
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onLogout,
    required this.getMyProfileUseCase,
    required this.getHomeEventPreviewUseCase,
    this.getMyHistoryUseCase,
  });

  final Future<void> Function() onLogout;
  final GetMyProfileUseCase getMyProfileUseCase;
  final GetHomeEventPreviewUseCase getHomeEventPreviewUseCase;
  final GetMyHistoryUseCase? getMyHistoryUseCase;

  @override
  Widget build(BuildContext context) {
    return HomeDashboardContent(
      onLogout: onLogout,
      getMyProfileUseCase: getMyProfileUseCase,
      getHomeEventPreviewUseCase: getHomeEventPreviewUseCase,
      getMyHistoryUseCase: getMyHistoryUseCase,
      showNotificationEntry: true,
    );
  }
}

// --- Dashboard Content --------------------------------------------------------
class HomeDashboardContent extends ConsumerStatefulWidget {
  const HomeDashboardContent({
    super.key,
    required this.onLogout,
    required this.getMyProfileUseCase,
    required this.getHomeEventPreviewUseCase,
    this.getMyHistoryUseCase,
    this.showNotificationEntry = true,
  });
  final Future<void> Function() onLogout;
  final GetMyProfileUseCase getMyProfileUseCase;
  final GetHomeEventPreviewUseCase getHomeEventPreviewUseCase;
  final GetMyHistoryUseCase? getMyHistoryUseCase;
  final bool showNotificationEntry;

  @override
  ConsumerState<HomeDashboardContent> createState() =>
      _HomeDashboardContentState();
}

class _HomeDashboardContentState extends ConsumerState<HomeDashboardContent>
    with TickerProviderStateMixin {
  static const _scrollStorageKey = PageStorageKey<String>(
    'home_dashboard_scroll',
  );

  late final HomeDashboardNotifierDependencies _homeDashboardDependencies;
  late final StateNotifierProvider<HomeDashboardNotifier, HomeDashboardState>
  _homeDashboardStateProvider;
  late final HomeEventPreviewNotifierDependencies _homeEventPreviewDependencies;
  late final StateNotifierProvider<
    HomeEventPreviewNotifier,
    HomeEventPreviewState
  >
  _homeEventPreviewStateProvider;

  late AnimationController _staggerCtrl;
  late List<Animation<double>> _fadeAnims;
  late List<Animation<Offset>> _slideAnims;
  bool _hasShownFaceEnrollmentReminderDialog = false;
  Future<AttendanceHistoryPageResult>? _attendancePreview;

  static const _quickActions = [
    _QuickAction(
      Icons.history_rounded,
      'Lịch sử\nĐiểm danh',
      AppRoutes.attendanceHistory,
      Color(0xFF0288D1),
    ),
    _QuickAction(
      Icons.notifications_rounded,
      'Thông báo',
      AppRoutes.notifications,
      Color(0xFF006064),
    ),
    _QuickAction(
      Icons.category_rounded,
      'Danh mục\nSự kiện',
      AppRoutes.eventFilters,
      UniYouthTheme.primary,
    ),
    _QuickAction(
      Icons.history_edu_rounded,
      'Lịch sử\nĐiểm số',
      AppRoutes.pointsHistory,
      Color(0xFF00695C),
    ),
    _QuickAction(
      Icons.support_agent_rounded,
      'Hỗ trợ\nSinh viên',
      AppRoutes.supportChat,
      Color(0xFF5E35B1),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _attendancePreview = _loadAttendancePreview();
    _staggerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnims = List.generate(6, (i) {
      final start = i * 0.1;
      final end = (start + 0.4).clamp(0.0, 1.0);
      return Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(
          parent: _staggerCtrl,
          curve: Interval(start, end, curve: Curves.easeOut),
        ),
      );
    });

    _slideAnims = List.generate(6, (i) {
      final start = i * 0.1;
      final end = (start + 0.4).clamp(0.0, 1.0);
      return Tween<Offset>(
        begin: const Offset(0, 0.3),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: _staggerCtrl,
          curve: Interval(start, end, curve: Curves.easeOutCubic),
        ),
      );
    });

    _homeDashboardDependencies = HomeDashboardNotifierDependencies(
      getMyProfileUseCase: widget.getMyProfileUseCase,
      onLogout: widget.onLogout,
    );
    _homeDashboardStateProvider = homeDashboardNotifierByDependenciesProvider(
      _homeDashboardDependencies,
    );
    _homeEventPreviewDependencies = HomeEventPreviewNotifierDependencies(
      getHomeEventPreviewUseCase: widget.getHomeEventPreviewUseCase,
    );
    _homeEventPreviewStateProvider =
        homeEventPreviewNotifierByDependenciesProvider(
          _homeEventPreviewDependencies,
        );
    _staggerCtrl.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _syncProfile();
      unawaited(_loadHomeEventPreview());
      if (widget.showNotificationEntry) {
        ref.read(notificationUnreadSyncControllerProvider).syncUnreadCount();
      }
    });
  }

  @override
  void dispose() {
    _staggerCtrl.dispose();
    super.dispose();
  }

  // -- Load profile để lấy tên & avatar --------------------------------------
  Future<void> _syncProfile() async {
    await ref.read(_homeDashboardStateProvider.notifier).syncProfile();
    if (!mounted || _hasShownFaceEnrollmentReminderDialog) {
      return;
    }

    final dashboardState = ref.read(_homeDashboardStateProvider);
    if (dashboardState.isLoadingProfile ||
        dashboardState.hasActiveFaceProfile) {
      return;
    }

    _hasShownFaceEnrollmentReminderDialog = true;
    await _showFaceEnrollmentReminderDialog();
  }

  Future<void> _loadHomeEventPreview() =>
      ref.read(_homeEventPreviewStateProvider.notifier).loadPreview();

  Future<void> _logout() async {
    await ref.read(_homeDashboardStateProvider.notifier).logout();
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).pushNamed(AppRoutes.notifications);
  }

  void _openEventsTab() {
    _openPrimaryDestinationTab(
      context: context,
      ref: ref,
      tab: NavigationShellTab.events,
    );
  }

  void _openProfileTab() {
    _openPrimaryDestinationTab(
      context: context,
      ref: ref,
      tab: NavigationShellTab.profile,
    );
  }

  Future<void> _showFaceEnrollmentReminderDialog() async {
    final shouldOpenProfile = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 12, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _kBlueLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.face_retouching_natural_rounded,
                  color: _kBlue,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Bạn chưa đăng ký khuôn mặt',
                    style: TextStyle(
                      color: _kTextDark,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                icon: const Icon(Icons.close_rounded, color: _kTextMid),
              ),
            ],
          ),
          content: const Text(
            'Hãy đăng ký khuôn mặt để dùng check-in bằng face nhanh hơn và ổn định hơn trong các sự kiện có bật xác minh khuôn mặt.',
            style: TextStyle(color: _kTextMid, fontSize: 13, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Để sau'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text(
                'Đăng ký ngay',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );

    if (shouldOpenProfile == true && mounted) {
      _openProfileTab();
    }
  }

  Future<void> _openEventDetail(int eventId) async {
    await Navigator.of(
      context,
    ).pushNamed(AppRoutes.eventDetail, arguments: eventId);
  }

  Widget _animated(int i, Widget child) => FadeTransition(
    opacity: _fadeAnims[i],
    child: SlideTransition(position: _slideAnims[i], child: child),
  );

  /// Lấy tên ngắn (tên + đệm cuối) để hiển thị lời chào gọn
  String _shortName(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length <= 2) return fullName;
    // Họ + tên (bỏ đệm ở giữa) → VD: "Nguyễn Văn An" → "An"
    return parts.last;
  }

  Future<AttendanceHistoryPageResult>? _loadAttendancePreview() => widget
      .getMyHistoryUseCase
      ?.call(filter: const AttendanceHistoryFilter(pageNumber: 1, pageSize: 5));

  Future<void> _refreshHome() async {
    setState(() => _attendancePreview = _loadAttendancePreview());
    await Future.wait([_loadHomeEventPreview(), _syncProfile()]);
  }

  /// Chọn lời chào theo giờ trong ngày
  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Chào buổi sáng';
    if (hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.showNotificationEntry) {
      ref.watch(notificationUnreadSyncControllerProvider);
    }
    final dashboardState = ref.watch(_homeDashboardStateProvider);
    final homeEventPreviewState = ref.watch(_homeEventPreviewStateProvider);

    return RefreshIndicator(
      onRefresh: _refreshHome,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        key: _scrollStorageKey,
        slivers: [
          SliverToBoxAdapter(child: _animated(0, _buildHeader(dashboardState))),
          SliverToBoxAdapter(
            child: _animated(1, _buildHeroBanner(homeEventPreviewState)),
          ),
          if (_attendancePreview != null)
            SliverToBoxAdapter(child: _buildAttendancePreview()),
          SliverToBoxAdapter(
            child: _SectionTitle(
              title: 'Lịch sự kiện',
              action: 'Xem tất cả',
              onAction: _openEventsTab,
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            ),
          ),
          SliverToBoxAdapter(
            child: _buildEventPreviewRow(homeEventPreviewState),
          ),
          SliverToBoxAdapter(
            child: _SectionTitle(
              title: 'Tiện ích',
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns =
                      MediaQuery.textScalerOf(context).scale(14) > 20 ? 1 : 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final action in _quickActions)
                        SizedBox(
                          width:
                              (constraints.maxWidth - (columns - 1) * 10) /
                              columns,
                          child: _QuickActionCard(action: action),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  // ─── Header với lời chào tên người dùng ─────────────────────────────────
  Widget _buildHeader(HomeDashboardState dashboardState) {
    final hasAvatar =
        dashboardState.avatarUrl != null &&
        dashboardState.avatarUrl!.isNotEmpty;
    final unreadCount = widget.showNotificationEntry
        ? ref.watch(notificationUnreadCountProvider)
        : 0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // -- Greeting + Name ----------------------------------------------
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting(),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
                // Tên người dùng
                dashboardState.isLoadingProfile
                    ? Container(
                        height: 22,
                        width: 140,
                        decoration: BoxDecoration(
                          color: _kBlueLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      )
                    : Text(
                        dashboardState.fullName != null &&
                                dashboardState.fullName!.isNotEmpty
                            ? _shortName(dashboardState.fullName!)
                            : _greeting(),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: _kTextDark,
                          height: 1.2,
                          letterSpacing: -0.4,
                        ),
                      ),
              ],
            ),
          ),

          // -- Notification bell --------------------------------------------
          if (widget.showNotificationEntry) ...[
            GestureDetector(
              onTap: _openNotifications,
              child: Stack(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: _kBlue.withValues(alpha: 0.1),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.notifications_outlined,
                      color: _kTextDark,
                      size: 22,
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: UniYouthTheme.danger,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
          ],

          // -- Avatar / Logout -----------------------------------------------
          GestureDetector(
            onTap: () => _showLogoutDialog(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [_kBlue, _kCyan],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _kBlue.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipOval(
                child: hasAvatar
                    ? Image.network(
                        dashboardState.avatarUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(
                              Icons.person_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                      )
                    : dashboardState.isLoadingProfile
                    ? const Padding(
                        padding: EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.person_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLogoutDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Đăng xuất',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text('Bạn có chắc muốn đăng xuất không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _kBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Đăng xuất',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) _logout();
  }

  Widget _buildHeroBanner(HomeEventPreviewState state) {
    final now = DateTime.now();
    final upcoming =
        state.items.where((item) => item.startTime.isAfter(now)).toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final next = upcoming.firstOrNull;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(color: UniYouthTheme.line),
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [
            UniYouthTheme.primaryLight,
            UniYouthTheme.skySurface,
            UniYouthTheme.mintSurface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateTimeFormatter.formatDate(now),
                      style: text.labelMedium,
                    ),
                    const SizedBox(height: 5),
                    Text('Điểm danh sự kiện', style: text.headlineSmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.qr_code_scanner_rounded,
                size: 30,
                color: UniYouthTheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (next == null)
            const Text('Chuẩn bị mã QR từ ban tổ chức để bắt đầu.')
          else
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openEventDetail(next.eventId),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Sắp tới · ${next.eventName}'),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.attendanceMethods),
            icon: const Icon(Icons.how_to_reg_outlined),
            label: const Text('Bắt đầu điểm danh'),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendancePreview() =>
      FutureBuilder<AttendanceHistoryPageResult>(
        future: _attendancePreview,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting ||
              !snapshot.hasData) {
            return const SizedBox.shrink();
          }
          final items = snapshot.requireData.items;
          final latest = items.firstOrNull;
          final checkedToday = items.any(
            (item) =>
                item.isValid == true &&
                DateUtils.isSameDay(
                  item.checkInTime?.toLocal(),
                  DateTime.now(),
                ),
          );
          return Container(
            margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            decoration: BoxDecoration(
              color: UniYouthTheme.lilacSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              leading: const Icon(
                Icons.timeline_rounded,
                color: UniYouthTheme.violet,
              ),
              title: Text(
                checkedToday ? 'Đã điểm danh hôm nay' : 'Hoạt động điểm danh',
              ),
              subtitle: Text(latest?.eventName ?? 'Chưa có lượt điểm danh'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRoutes.attendanceHistory),
            ),
          );
        },
      );

  Widget _buildEventPreviewSkeleton() {
    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 96,
            decoration: BoxDecoration(
              color: _kBlueLight,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 12,
                  width: 140,
                  decoration: BoxDecoration(
                    color: _kBlueLight,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 12,
                  width: 90,
                  decoration: BoxDecoration(
                    color: _kBlueLight,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 24,
                  width: 76,
                  decoration: BoxDecoration(
                    color: _kBlueLight,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventPreviewCard(HomeEventPreviewItem item) {
    final color = EventStatusUiMapper.foregroundColor(item.status);
    return Material(
      color: Colors.white,
      child: ListTile(
        onTap: () => _openEventDetail(item.eventId),
        leading: Text(DateTimeFormatter.formatDate(item.startTime)),
        title: Text(item.eventName),
        subtitle: Wrap(
          spacing: 8,
          children: [
            Text(item.statusName ?? 'Không rõ', style: TextStyle(color: color)),
            if (item.hasAvailableSlots &&
                EventStatusParser.fromApiValue(item.status) == EventStatus.open)
              const Text('Còn chỗ'),
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }

  Widget _buildEventPreviewRow(HomeEventPreviewState state) {
    if (state.isLoading) {
      return SizedBox(
        height: 192,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: 3,
          separatorBuilder: (context, index) => const SizedBox(width: 12),
          itemBuilder: (context, index) => _buildEventPreviewSkeleton(),
        ),
      );
    }

    if (state.errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFFCDD2)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Không thể tải sự kiện nổi bật',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _kTextDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                state.errorMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  color: _kTextMid,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _loadHomeEventPreview,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _kBlueLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Thử lại',
                    style: TextStyle(
                      color: _kBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Icon(Icons.event_busy_rounded, color: _kBlueSky, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Hiện chưa có sự kiện để khám phá',
                  style: TextStyle(
                    fontSize: 13,
                    color: _kTextMid,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            for (final item in state.items) ...[
              _buildEventPreviewCard(item),
              const Divider(height: 1),
            ],
          ],
        ),
      ),
    );
  }
}

// --- Shared Widgets -----------------------------------------------------------
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.action,
    this.onAction,
    required this.padding,
  });
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: _kBlue,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: _kTextDark,
              ),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction(this.icon, this.label, this.route, this.color);
  final IconData icon;
  final String label;
  final String route;
  final Color color;
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({required this.action});
  final _QuickAction action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).pushNamed(action.route),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(action.icon, color: action.color),
              const SizedBox(height: 7),
              Text(action.label.replaceAll('\n', ' ')),
            ],
          ),
        ),
      ),
    );
  }
}
