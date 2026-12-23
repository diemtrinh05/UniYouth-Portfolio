class PointAnalyticsBucket {
  const PointAnalyticsBucket(this.label, this.points);

  final String label;
  final int points;
}

class PointsAnalyticsModel {
  const PointsAnalyticsModel({
    required this.year,
    required this.totalPoints,
    required this.months,
    required this.categories,
  });

  final int year;
  final int totalPoints;
  final List<PointAnalyticsBucket> months;
  final List<PointAnalyticsBucket> categories;

  factory PointsAnalyticsModel.fromApiResponse(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    return PointsAnalyticsModel(
      year: data['year'] as int,
      totalPoints: data['totalPoints'] as int,
      months: (data['months'] as List)
          .map((item) {
            return PointAnalyticsBucket(
              'Tháng ${item['month']}',
              item['points'] as int,
            );
          })
          .toList(growable: false),
      categories: (data['categories'] as List)
          .map((item) {
            return PointAnalyticsBucket(
              item['categoryName'] as String,
              item['points'] as int,
            );
          })
          .toList(growable: false),
    );
  }
}
