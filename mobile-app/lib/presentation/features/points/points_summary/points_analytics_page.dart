import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/models/points/points_analytics_model.dart';
import '../../../app/providers/app_foundation_providers.dart';
import '../../../shared/error_widgets/app_error_view.dart';
import '../../../shared/uniyouth_theme.dart';

final _analyticsProvider = FutureProvider.autoDispose
    .family<PointsAnalyticsModel, int>((ref, year) {
      return ref
          .watch(pointsRemoteDataSourceProvider)
          .getMyPointsAnalytics(year);
    });

class PointsAnalyticsPage extends ConsumerStatefulWidget {
  const PointsAnalyticsPage({super.key});

  @override
  ConsumerState<PointsAnalyticsPage> createState() =>
      _PointsAnalyticsPageState();
}

class _PointsAnalyticsPageState extends ConsumerState<PointsAnalyticsPage> {
  int _year = DateTime.now().year.clamp(2000, 2100);

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(_analyticsProvider(_year));
    return Scaffold(
      backgroundColor: UniYouthTheme.canvas,
      appBar: AppBar(
        title: const Text('Thống kê điểm'),
        backgroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Năm trước',
                  onPressed: _year > 2000
                      ? () => setState(() => _year--)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  'Năm $_year',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                IconButton(
                  tooltip: 'Năm sau',
                  onPressed: _year < 2100
                      ? () => setState(() => _year++)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: analytics.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => AppErrorView(
                title: 'Không thể tải thống kê',
                message: 'Vui lòng kiểm tra kết nối và thử lại.',
                onRetry: () async => ref.invalidate(_analyticsProvider(_year)),
              ),
              data: (data) => RefreshIndicator(
                onRefresh: () async =>
                    ref.refresh(_analyticsProvider(_year).future),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Card(
                      color: UniYouthTheme.primaryLight,
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Tổng điểm hoạt động'),
                            Text(
                              '${data.totalPoints}',
                              style: Theme.of(context).textTheme.headlineLarge
                                  ?.copyWith(
                                    color: UniYouthTheme.primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const Text(
                              'Theo ngày bắt đầu sự kiện trong năm dương lịch.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (data.categories.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Chưa có bản ghi điểm trong năm này.'),
                      ),
                    _PointChart(title: 'Theo tháng', buckets: data.months),
                    const SizedBox(height: 12),
                    if (data.categories.isNotEmpty)
                      _PointChart(
                        title: 'Theo loại hoạt động',
                        buckets: data.categories,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PointChart extends StatelessWidget {
  const _PointChart({required this.title, required this.buckets});
  final String title;
  final List<PointAnalyticsBucket> buckets;

  @override
  Widget build(BuildContext context) {
    final maximum = buckets.fold<int>(
      1,
      (max, bucket) => bucket.points.abs() > max ? bucket.points.abs() : max,
    );
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            for (final bucket in buckets)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(bucket.label)),
                        const SizedBox(width: 12),
                        Text(
                          '${bucket.points}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: bucket.points.abs() / maximum,
                      ),
                      duration: const Duration(milliseconds: 350),
                      builder: (_, fraction, _) => ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: fraction,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(8),
                          color: bucket.points < 0
                              ? Colors.red.shade700
                              : UniYouthTheme.primary,
                          backgroundColor: UniYouthTheme.canvas,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
