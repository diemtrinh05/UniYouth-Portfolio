import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uniyouth_app/domain/usecases/attendance/check_in_usecase.dart';
import 'package:uniyouth_app/domain/usecases/profile/get_my_profile_usecase.dart';
import 'package:uniyouth_app/presentation/app/providers/app_provider_graph.dart';
import 'package:uniyouth_app/presentation/app/router/app_routes.dart';
import 'package:uniyouth_app/presentation/dev/dev_api_config_screen.dart';
import 'package:uniyouth_app/presentation/features/attendance/attendance_result/attendance_result_page.dart';
import 'package:uniyouth_app/presentation/features/events/event_detail/event_detail_page.dart';
import 'package:uniyouth_app/presentation/features/events/event_filters/event_filters_page.dart';
import 'package:uniyouth_app/presentation/features/points/points_summary/points_summary_page.dart';
import 'package:uniyouth_app/presentation/features/profile/change_password/change_password_page.dart';
import 'package:uniyouth_app/presentation/features/profile/profile_edit/profile_edit_page.dart';
import 'package:uniyouth_app/presentation/shared/uniyouth_theme.dart';

import '../test_support/provider_overrides.dart';

const _surface = ValueKey('screen capture');
const _event = 'Ngày hội tình nguyện';
const _profile = MyProfile(
  userId: 1,
  code: 'DEMO001',
  fullName: 'Nguyễn Minh Anh',
  email: 'minh.anh@example.test',
  phone: '0900000000',
  avatarUrl: null,
  gender: true,
  dateOfBirth: null,
  address: 'Thành phố Hồ Chí Minh',
  role: 'Sinh viên',
  unitName: 'Đoàn Khoa Công nghệ thông tin',
  unitId: 1,
  positionId: 1,
  joinDate: null,
  position: 'Đoàn viên',
  instituteName: 'Khoa Công nghệ thông tin',
  instituteId: 1,
  status: 1,
  lastLoginDate: null,
  createdDate: null,
);

final _responses = <String, Object>{
  '/api/events/1': {
    'eventId': 1,
    'eventName': _event,
    'description': 'Hoạt động vì cộng đồng dành cho sinh viên.',
    'startTime': '2026-12-19T02:00:00Z',
    'endTime': '2026-12-19T05:00:00Z',
    'location': 'Khuôn viên trường',
    'status': 'Upcoming',
    'statusName': 'Sắp diễn ra',
    'eventType': {'typeId': 1, 'typeName': 'Tình nguyện'},
    'maxParticipants': 50,
    'hasAvailableSlots': true,
  },
  '/api/events/1/my-registration': {'isRegistered': false},
  '/api/attendance/check-status/1': {'hasAttended': false},
  '/api/event-types': [
    {
      'typeId': 1,
      'typeName': 'Tình nguyện',
      'description': 'Hoạt động vì cộng đồng',
    },
    {
      'typeId': 2,
      'typeName': 'Học thuật',
      'description': 'Hội thảo và tọa đàm',
    },
    {
      'typeId': 3,
      'typeName': 'Văn hóa',
      'description': 'Sinh hoạt và giao lưu',
    },
  ],
  '/api/users/me/points': {
    'fullName': 'Nguyễn Minh Anh',
    'code': 'DEMO001',
    'totalPoints': 45,
    'eventsParticipated': 7,
    'validAttendances': 6,
  },
  '/api/positions': [
    {'positionId': 1, 'positionName': 'Đoàn viên', 'instituteId': 1},
  ],
};

CheckInResult _result({required bool valid}) => CheckInResult(
  isValid: valid,
  invalidReason: valid ? null : 'OUT_OF_RANGE',
  distance: valid ? 10 : 500,
  pointsAwarded: valid
      ? const CheckInPointsAwarded(
          points: 5,
          pointType: 'Điểm hoạt động',
          roleType: 'Đoàn viên',
          currentTotalPoints: 45,
        )
      : null,
  isSuccess: valid,
  message: null,
  eventName: _event,
  checkInTime: DateTime(2026, 12, 19, 9),
  attendanceId: valid ? 1 : null,
  faceVerified: null,
  faceConfidence: null,
  faceVerificationStatus: null,
  faceVerificationMessage: null,
  riskScore: null,
  riskLevel: null,
);

Future<void> _capture(WidgetTester tester, String name) async {
  final folder = Platform.environment['UI_SHOT_DIR'];
  if (folder == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_surface),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    try {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final file = File('$folder/flutter-$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _open(
  WidgetTester tester,
  Widget Function(WidgetRef ref) screen,
) async {
  final config = await createTestApiConfigService();
  final dio = Dio();
  addTearDown(() => dio.close(force: true));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) {
        final fixture = _responses[request.path.toLowerCase()];
        if (request.method != 'GET' || fixture == null) {
          handler.reject(
            DioException(
              requestOptions: request,
              error: 'Unexpected UI test request',
            ),
          );
          return;
        }
        handler.resolve(
          Response(
            requestOptions: request,
            statusCode: 200,
            data: {'success': true, 'data': fixture},
          ),
        );
      },
    ),
  );
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  var theme = UniYouthTheme.light();
  final fontPath = Platform.environment['UI_SHOT_FONT'];
  if (fontPath != null) {
    final bytes = File(fontPath).readAsBytesSync();
    final font = FontLoader('Capture')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await tester.runAsync(font.load);
    theme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Capture'),
    );
  }
  await tester.pumpWidget(
    RepaintBoundary(
      key: _surface,
      child: ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          apiConfigServiceProvider.overrideWithValue(config),
        ],
        child: MaterialApp(
          theme: theme,
          routes: {
            AppRoutes.pointsHistory: (_) =>
                const Scaffold(body: Text('Lịch sử đã mở')),
          },
          home: Consumer(builder: (_, ref, _) => screen(ref)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _checkView(WidgetTester tester, String name) async {
  expect(tester.takeException(), isNull);
  await _capture(tester, name);
  tester.view.physicalSize = const Size(320, 700);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('API config updates preview from server IP', (tester) async {
    await _open(tester, (_) => const DevApiConfigScreen());
    final field = find.byType(TextField).first;
    await tester.ensureVisible(field);
    await tester.enterText(field, '192.0.2.12');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.textContaining('192.0.2.12'), findsAtLeastNWidgets(2));
    await _checkView(tester, 'dev-api-config');
  });

  for (final valid in [true, false]) {
    testWidgets(
      'attendance result displays ${valid ? 'valid' : 'invalid'} attendance',
      (tester) async {
        await _open(
          tester,
          (_) => AttendanceResultPage(result: _result(valid: valid)),
        );
        expect(find.text(_event), findsOneWidget);
        expect(
          find.text('Điểm thưởng nhận được'),
          valid ? findsOneWidget : findsNothing,
        );
        await _checkView(
          tester,
          valid ? 'attendance-result' : 'attendance-result-invalid',
        );
      },
    );
  }

  testWidgets(
    'event detail loads event and registration and attendance sections',
    (tester) async {
      await _open(
        tester,
        (ref) => EventDetailPage(
          eventId: 1,
          getEventDetailUseCase: ref.read(getEventDetailUseCaseProvider),
          getMyRegistrationUseCase: ref.read(getMyRegistrationUseCaseProvider),
          registerEventUseCase: ref.read(registerEventUseCaseProvider),
          cancelRegistrationUseCase: ref.read(
            cancelRegistrationUseCaseProvider,
          ),
          checkAttendanceStatusUseCase: ref.read(
            checkAttendanceStatusUseCaseProvider,
          ),
        ),
      );
      expect(find.text(_event), findsOneWidget);
      expect(find.text('Đăng ký của tôi'), findsOneWidget);
      expect(find.text('Điểm danh của tôi'), findsOneWidget);
      await _checkView(tester, 'event-detail');
    },
  );

  testWidgets('event categories can be selected and deselected', (
    tester,
  ) async {
    await _open(
      tester,
      (ref) => EventFiltersPage(
        getEventTypesUseCase: ref.read(getEventTypesUseCaseProvider),
      ),
    );
    await tester.tap(find.text('Tình nguyện'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await _checkView(tester, 'event-filters');
    await tester.tap(find.text('Tình nguyện'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('points summary opens history', (tester) async {
    await _open(
      tester,
      (ref) => PointsSummaryPage(
        getMyPointsUseCase: ref.read(getMyPointsUseCaseProvider),
      ),
    );
    expect(find.text('45'), findsOneWidget);
    await _checkView(tester, 'points-summary');
    await tester.ensureVisible(find.text('Xem lịch sử điểm'));
    await tester.tap(find.text('Xem lịch sử điểm'));
    await tester.pumpAndSettle();
    expect(find.text('Lịch sử đã mở'), findsOneWidget);
  });

  testWidgets('profile edit keeps the loaded form and the save action', (
    tester,
  ) async {
    await _open(
      tester,
      (ref) => ProfileEditPage(
        initialProfile: _profile,
        getPositionOptionsUseCase: ref.read(getPositionOptionsUseCaseProvider),
        updateMyProfileUseCase: ref.read(updateMyProfileUseCaseProvider),
      ),
    );
    expect(find.text('Nguyễn Minh Anh'), findsOneWidget);
    expect(find.text('Lưu thay đổi'), findsOneWidget);
    await _checkView(tester, 'profile-edit');
  });

  testWidgets('password form validates missing inputs', (tester) async {
    await _open(
      tester,
      (ref) => ChangePasswordPage(
        changePasswordUseCase: ref.read(changePasswordUseCaseProvider),
      ),
    );
    await _checkView(tester, 'change-password');
    final submit = find.text('Đổi mật khẩu').last;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.textContaining('Vui lòng nhập'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
