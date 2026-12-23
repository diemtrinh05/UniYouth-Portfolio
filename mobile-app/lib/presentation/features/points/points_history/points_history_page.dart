import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/loading_rows.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../shared/uniyouth_theme.dart';

import '../../../../../domain/usecases/points/get_points_history_usecase.dart';
import '../../../shared/error_widgets/app_error_snackbar.dart';
import '../../../shared/error_widgets/app_error_view.dart';
import 'state/points_history_notifier.dart';
import 'state/points_history_provider.dart';
import 'state/points_history_state.dart';

const _kBlue = UniYouthTheme.primary;
const _kBg = UniYouthTheme.canvas;
const _kTextDark = UniYouthTheme.ink;

class PointsHistoryPage extends ConsumerStatefulWidget {
  const PointsHistoryPage({super.key, required this.getPointsHistoryUseCase});

  final GetPointsHistoryUseCase getPointsHistoryUseCase;

  @override
  ConsumerState<PointsHistoryPage> createState() => _PointsHistoryPageState();
}

class _PointsHistoryPageState extends ConsumerState<PointsHistoryPage> {
  static const int _defaultPageSize = 20;

  final ScrollController _scrollController = ScrollController();
  late final PointsHistoryNotifierDependencies _pointsHistoryDependencies;
  late final StateNotifierProvider<PointsHistoryNotifier, PointsHistoryState>
  _pointsHistoryStateProvider;

  @override
  void initState() {
    super.initState();
    _pointsHistoryDependencies = PointsHistoryNotifierDependencies(
      getPointsHistoryUseCase: widget.getPointsHistoryUseCase,
      defaultPageSize: _defaultPageSize,
    );
    _pointsHistoryStateProvider = pointsHistoryNotifierByDependenciesProvider(
      _pointsHistoryDependencies,
    );
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_loadFirstPage());
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    final state = ref.read(_pointsHistoryStateProvider);
    if (state.isInitialLoading || state.isLoadingMore || !state.hasNextPage) {
      return;
    }
    if (!_scrollController.hasClients) {
      return;
    }

    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      unawaited(_loadMore());
    }
  }

  Future<void> _loadFirstPage() =>
      ref.read(_pointsHistoryStateProvider.notifier).syncInitial();

  Future<void> _loadMore() =>
      ref.read(_pointsHistoryStateProvider.notifier).loadMore();

  void _showSnackBar(String message) =>
      AppErrorSnackBar.show(context, message: message);

  String _formatDateTime(DateTime? value) {
    if (value == null) {
      return 'Không có';
    }

    return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  String _safeText(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? 'Không có' : normalized;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PointsHistoryState>(_pointsHistoryStateProvider, (
      previous,
      next,
    ) {
      final loadMoreErrorMessage = next.loadMoreErrorMessage;
      if (loadMoreErrorMessage == null) {
        return;
      }
      _showSnackBar(loadMoreErrorMessage);
      ref.read(_pointsHistoryStateProvider.notifier).clearLoadMoreError();
    });

    final state = ref.watch(_pointsHistoryStateProvider);

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _kTextDark,
        elevation: 0,
        title: const Text(
          'Lịch sử điểm',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20),
        ),
      ),
      body: _buildBody(state),
    );
  }

  Widget _buildBody(PointsHistoryState state) {
    if (state.isInitialLoading) {
      return const LoadingRows();
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return AppErrorView(
        title: 'Không thể tải lịch sử điểm',
        message: state.errorMessage!,
        onRetry: _loadFirstPage,
      );
    }

    if (state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadFirstPage,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 36),
          children: const [
            AppStatusView(
              icon: Icons.history_edu_rounded,
              title: 'Không có lịch sử điểm',
              message: 'Các khoản điểm đã ghi nhận sẽ xuất hiện tại đây.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFirstPage,
      color: _kBlue,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        itemCount: state.items.length + (state.isLoadingMore ? 2 : 1),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildSummaryChips(
              totalCount: state.totalCount,
              totalPoints: state.totalPoints,
            );
          }

          final itemIndex = index - 1;
          if (itemIndex >= state.items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: _kBlue)),
            );
          }

          return _buildHistoryCard(state.items[itemIndex]);
        },
      ),
    );
  }

  Widget _buildSummaryChips({
    required int totalCount,
    required int totalPoints,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        children: [
          _SummaryChip(
            label: '$totalCount bản ghi',
            icon: Icons.list_rounded,
            color: _kBlue,
          ),
          _SummaryChip(
            label: '$totalPoints điểm',
            icon: Icons.stars_rounded,
            color: const Color(0xFF00897B),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(PointsHistoryItem item) {
    final color = item.points >= 0
        ? UniYouthTheme.success
        : UniYouthTheme.danger;
    final points = item.points >= 0
        ? '+${item.points}'
        : item.points.toString();
    final info = [
      item.pointType,
      item.roleType,
      item.awardedByName,
    ].whereType<String>().where((text) => text.trim().isNotEmpty).join(' · ');
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          ListTile(
            title: Text(_safeText(item.eventName)),
            subtitle: Text(
              [
                _formatDateTime(item.createdDate),
                if (info.isNotEmpty) info,
              ].join('\n'),
            ),
            trailing: Text(
              points,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
