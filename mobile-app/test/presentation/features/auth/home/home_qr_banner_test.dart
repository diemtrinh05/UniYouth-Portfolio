import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uniyouth_app/domain/usecases/events/get_home_event_preview_usecase.dart';
import 'package:uniyouth_app/domain/usecases/profile/get_my_profile_usecase.dart';
import 'package:uniyouth_app/presentation/app/router/app_routes.dart';
import 'package:uniyouth_app/presentation/features/attendance/attendance_methods_page.dart';
import 'package:uniyouth_app/presentation/features/auth/home_page.dart';

void main() {
  for (final width in [320, 390, 430]) {
    testWidgets('attendance entry opens the scanner at $width px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width.toDouble(), 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(width == 430 ? 1.3 : 1),
                disableAnimations: width == 390,
              ),
              child: child!,
            ),
            home: Scaffold(
              body: HomeDashboardContent(
                onLogout: () async {},
                getMyProfileUseCase: const GetMyProfileUseCase(
                  repository: _DemoProfileRepository(),
                ),
                getHomeEventPreviewUseCase: _EmptyEventPreview(),
                showNotificationEntry: false,
              ),
            ),
            routes: {
              AppRoutes.attendanceMethods: (_) => const AttendanceMethodsPage(),
              AppRoutes.attendanceQrScan: (_) =>
                  const Scaffold(body: Text('Scanner route')),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Bắt đầu điểm danh'));
      await tester.tap(find.text('Bắt đầu điểm danh'));
      await tester.pumpAndSettle();
      expect(find.byType(AttendanceMethodsPage), findsOneWidget);
      await tester.ensureVisible(find.text('Mở máy quét'));
      await tester.tap(find.text('Mở máy quét'));
      await tester.pumpAndSettle();
      expect(find.text('Scanner route'), findsOneWidget);
    });
  }
}

class _DemoProfileRepository implements GetMyProfileRepository {
  const _DemoProfileRepository();

  @override
  Future<MyProfile> getMyProfile() async => const MyProfile(
    userId: 1,
    code: null,
    fullName: 'Demo Member',
    email: null,
    phone: null,
    avatarUrl: null,
    gender: null,
    dateOfBirth: null,
    address: null,
    role: null,
    unitName: null,
    unitId: null,
    positionId: null,
    joinDate: null,
    position: null,
    instituteName: null,
    instituteId: null,
    status: null,
    lastLoginDate: null,
    createdDate: null,
    hasActiveFaceProfile: true,
  );
}

class _EmptyEventPreview implements GetHomeEventPreviewUseCase {
  @override
  int get previewItemCount => 3;

  @override
  Future<List<HomeEventPreviewItem>> call() async => [];
}
