import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uniyouth_app/presentation/app/providers/app_foundation_providers.dart';
import 'package:uniyouth_app/presentation/features/points/points_summary/points_analytics_page.dart';

void main() {
  testWidgets('renders actual response and loads previous calendar year', (
    tester,
  ) async {
    final years = <int>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          final year = request.queryParameters['year'] as int;
          years.add(year);
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: {
                'data': {
                  'year': year,
                  'totalPoints': years.length == 1 ? -3 : 0,
                  'months': List.generate(
                    12,
                    (index) => {
                      'month': index + 1,
                      'points': index == 0 && years.length == 1 ? -3 : 0,
                    },
                  ),
                  'categories': years.length == 1
                      ? [
                          {'categoryName': 'Workshop', 'points': -3},
                        ]
                      : [],
                },
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: const MaterialApp(home: PointsAnalyticsPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('-3'), findsWidgets);
    await tester.tap(find.byTooltip('Năm trước'));
    await tester.pumpAndSettle();
    expect(years, [DateTime.now().year, DateTime.now().year - 1]);
    expect(find.text('Chưa có bản ghi điểm trong năm này.'), findsOneWidget);
  });
}
