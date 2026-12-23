import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uniyouth_app/domain/usecases/attendance/get_my_history_usecase.dart';
import 'package:uniyouth_app/presentation/app/providers/app_foundation_providers.dart';
import 'package:uniyouth_app/presentation/features/attendance/attendance_history/attendance_corrections_page.dart';

void main() {
  testWidgets('submits the selected attendance and refreshes its queue', (
    tester,
  ) async {
    Map<String, dynamic>? submission;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          if (request.method == 'POST') {
            submission = request.data as Map<String, dynamic>;
            handler.resolve(
              Response<void>(requestOptions: request, statusCode: 201),
            );
            return;
          }
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: request,
              statusCode: 200,
              data: {
                'data': [
                  if (submission != null)
                    {
                      'eventName': 'Sự kiện thử nghiệm',
                      'status': 0,
                      'requestedValidity': true,
                      'reason': 'Cần đối chiếu',
                    },
                ],
                'nextBeforeId': null,
              },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: const MaterialApp(
          home: AttendanceCorrectionsPage(
            attendance: AttendanceHistoryItem(
              attendanceId: 51,
              checkInTime: null,
              checkInMethod: null,
              isValid: false,
              invalidReason: null,
              distance: null,
              eventName: 'Sự kiện thử nghiệm',
              hasAttendancePointsAwarded: false,
              attendancePointId: null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Gửi yêu cầu'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập lý do điều chỉnh.'), findsOneWidget);
    expect(submission, isNull);

    await tester.enterText(find.byType(TextFormField), ' Cần đối chiếu ');
    await tester.tap(find.text('Gửi yêu cầu'));
    await tester.pumpAndSettle();

    expect(submission, {
      'attendanceId': 51,
      'requestedValidity': true,
      'reason': 'Cần đối chiếu',
    });
    expect(find.text('Chờ xử lý'), findsOneWidget);
  });
}
