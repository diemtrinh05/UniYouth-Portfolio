import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/uniyouth_motion.dart';

import '../../../shared/form_viewport.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../shared/uniyouth_theme.dart';

import '../../../../../core/location/location_service.dart';
import '../../../../../core/network/retry_policy/rate_limit_policy.dart';
import '../../../../../core/permissions/camera_permission_service.dart';
import '../../../../../core/permissions/location_permission_service.dart';
import '../../../../../domain/usecases/attendance/check_in_usecase.dart';
import '../../../app/providers/app_provider_graph.dart';
import '../attendance_result/attendance_result_page.dart';
import '../face_capture/attendance_face_capture_service.dart';
import '../../../shared/error_widgets/app_error_snackbar.dart';
import 'state/qr_check_in_notifier.dart';
import 'state/qr_check_in_provider.dart';
import 'state/qr_check_in_state.dart';

// ─── Design Tokens ─────────────────────────────────────────────────────────
const _kBg = UniYouthTheme.canvas;
const _kBlue = UniYouthTheme.primary;
const _kBlueMid = Color(0xFF1976D2);
const _kBlueSky = Color(0xFF42A5F5);
const _kCyan = UniYouthTheme.teal;
const _kBlueLight = UniYouthTheme.primaryLight;
const _kTextDark = UniYouthTheme.ink;
const _kTextMid = UniYouthTheme.muted;
const _kError = UniYouthTheme.danger;
const _kErrorBg = Color(0xFFFFEBEE);
const _kSuccess = UniYouthTheme.success;
const _kWarn = Color(0xFFE65100);

class QrScanPage extends ConsumerStatefulWidget {
  const QrScanPage({
    super.key,
    required this.cameraPermissionService,
    required this.locationPermissionService,
    required this.locationService,
    required this.checkInUseCase,
    required this.faceCaptureService,
    this.popOnSuccess = false,
    this.enableFaceVerification = false,
    this.expectedEventId,
  });

  final CameraPermissionService cameraPermissionService;
  final LocationPermissionService locationPermissionService;
  final LocationService locationService;
  final CheckInUseCase checkInUseCase;
  final AttendanceFaceCaptureService faceCaptureService;
  final bool popOnSuccess;
  final bool enableFaceVerification;
  final int? expectedEventId;

  @override
  ConsumerState<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends ConsumerState<QrScanPage>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _scannerController = MobileScannerController();
  late final QrCheckInNotifierDependencies _qrCheckInDependencies;
  late final StateNotifierProvider<QrCheckInNotifier, QrCheckInState>
  _qrCheckInStateProvider;
  String? _lastFeedbackMessage;
  bool _isCapturingFace = false;

  QrCheckInState get _state => ref.read(_qrCheckInStateProvider);
  CameraPermissionState? get _cameraPermissionState =>
      _state.cameraPermissionState;
  bool get _isCheckingCameraPermission => _state.isCheckingCameraPermission;
  bool get _isResolvingLocation => _state.isResolvingLocation;
  int get _checkInCooldownSeconds => _state.checkInCooldownSeconds;
  QrCheckInPhase get _phase => _state.phase;
  String? get _scannedQrToken => _state.scannedQrToken;
  GeoLocationPoint? get _capturedLocation => _state.capturedLocation;
  String? get _faceCaptureErrorMessage => _state.faceCaptureErrorMessage;
  String? get _locationErrorMessage => _state.locationErrorMessage;
  String? get _checkInErrorTitle => _state.checkInErrorTitle;
  String? get _checkInErrorMessage => _state.checkInErrorMessage;
  bool get _isCheckInRateLimited => _state.isCheckInRateLimited;
  _LocationIssueType? get _locationIssueType {
    switch (_state.locationIssueType) {
      case QrLocationIssueType.permissionDenied:
        return _LocationIssueType.permissionDenied;
      case QrLocationIssueType.permissionBlocked:
        return _LocationIssueType.permissionBlocked;
      case QrLocationIssueType.serviceDisabled:
        return _LocationIssueType.serviceDisabled;
      case QrLocationIssueType.unknown:
        return _LocationIssueType.unknown;
      case null:
        return null;
    }
  }

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseAnim = Tween<double>(begin: 0, end: 1.0).animate(_pulseCtrl);
    _qrCheckInDependencies = QrCheckInNotifierDependencies(
      cameraPermissionService: widget.cameraPermissionService,
      locationPermissionService: widget.locationPermissionService,
      locationService: widget.locationService,
      deviceInfoService: ref.read(checkInDeviceInfoServiceProvider),
      clientDeviceIdService: ref.read(checkInClientDeviceIdServiceProvider),
      checkInUseCase: widget.checkInUseCase,
      getCheckInRequirementsUseCase: ref.read(
        getCheckInRequirementsUseCaseProvider,
      ),
      enableFaceVerification: widget.enableFaceVerification,
      expectedEventId: widget.expectedEventId,
    );
    _qrCheckInStateProvider = qrCheckInNotifierByDependenciesProvider(
      _qrCheckInDependencies,
    );
    unawaited(
      ref.read(_qrCheckInStateProvider.notifier).initCameraPermission(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateScanMotion();
  }

  void _updateScanMotion() {
    final shouldScan =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        _state.phase == QrCheckInPhase.scanning;
    if (shouldScan && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!shouldScan) {
      _pulseCtrl.stop();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  // ── Permissions ────────────────────────────────────────────────────────────
  Future<void> _requestCameraPermission() =>
      ref.read(_qrCheckInStateProvider.notifier).requestCameraPermission();

  // ── Scan ───────────────────────────────────────────────────────────────────
  Future<void> _onDetect(BarcodeCapture capture) async {
    final token = _extractQrToken(capture);
    if (token == null) return;
    final handled = await ref
        .read(_qrCheckInStateProvider.notifier)
        .handleQrTokenDetected(token);
    if (!handled || !mounted) {
      return;
    }
    await _scannerController.stop();
  }

  String? _extractQrToken(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  Future<void> _scanAgain() async {
    if (_cameraPermissionState != CameraPermissionState.granted) return;
    ref.read(_qrCheckInStateProvider.notifier).resetScanSession();
    await _scannerController.start();
  }

  Future<void> _retryLocationCapture() =>
      ref.read(_qrCheckInStateProvider.notifier).retryLocationCapture();

  Future<void> _retryCheckIn() =>
      ref.read(_qrCheckInStateProvider.notifier).retryCheckIn();

  Future<void> _captureFaceForCheckIn() async {
    if (_isCapturingFace || !mounted) {
      return;
    }

    _isCapturingFace = true;
    try {
      final capturedFace = await widget.faceCaptureService.captureFaceEvidence(
        context,
      );
      if (!mounted) {
        return;
      }
      if (capturedFace == null) {
        ref.read(_qrCheckInStateProvider.notifier).cancelFaceCapture();
        return;
      }

      await ref
          .read(_qrCheckInStateProvider.notifier)
          .completeFaceCapture(capturedFace);
    } finally {
      _isCapturingFace = false;
    }
  }

  Future<void> _openAttendanceResultPage(CheckInResult result) async {
    final retry = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (resultContext) => AttendanceResultPage(
          result: result,
          onRetry: result.isValid
              ? null
              : () => Navigator.of(resultContext).pop(true),
        ),
      ),
    );
    if (!mounted) return;
    if (retry != true && widget.popOnSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    await _scanAgain();
  }

  void _showSnackBar(String message) =>
      AppErrorSnackBar.show(context, message: message);

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    ref.listen<QrCheckInState>(_qrCheckInStateProvider, (previous, next) {
      if (previous?.phase != next.phase) _updateScanMotion();
      final feedbackMessage = next.feedbackMessage;
      if (feedbackMessage != null && feedbackMessage != _lastFeedbackMessage) {
        _showSnackBar(feedbackMessage);
      }
      _lastFeedbackMessage = feedbackMessage;

      if (feedbackMessage != null) {
        ref.read(_qrCheckInStateProvider.notifier).clearFeedbackMessage();
      }

      final previousResult = previous?.checkInResult;
      final nextResult = next.checkInResult;
      if (previousResult == null && nextResult != null) {
        unawaited(_openAttendanceResultPage(nextResult));
      }

      final shouldOpenFaceCapture =
          previous?.isAwaitingFaceCapture != true && next.isAwaitingFaceCapture;
      if (shouldOpenFaceCapture) {
        unawaited(_captureFaceForCheckIn());
      }
    });
    ref.watch(_qrCheckInStateProvider);

    late final Widget content;
    if (_isCheckingCameraPermission) {
      content = const Scaffold(
        backgroundColor: _kBg,
        body: Center(
          child: CircularProgressIndicator(color: _kBlue, strokeWidth: 2.5),
        ),
      );
    } else if (_cameraPermissionState != CameraPermissionState.granted) {
      content = _buildPermissionDeniedScreen();
    } else {
      final scanning = _scannedQrToken == null;
      content = Scaffold(
        appBar: AppBar(
          title: const Text('Quét QR'),
          actions: [
            if (scanning)
              ValueListenableBuilder<MobileScannerState>(
                valueListenable: _scannerController,
                builder: (context, camera, child) {
                  if (camera.torchState == TorchState.unavailable) {
                    return const SizedBox.shrink();
                  }
                  final on = camera.torchState == TorchState.on;
                  return IconButton(
                    tooltip: on ? 'Tắt đèn pin' : 'Bật đèn pin',
                    onPressed: camera.isRunning
                        ? _scannerController.toggleTorch
                        : null,
                    icon: Icon(on ? Icons.flashlight_on : Icons.flashlight_off),
                  );
                },
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                flex: scanning ? 3 : 1,
                child: ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _scannerController,
                        onDetect: _onDetect,
                      ),
                      if (scanning) ...[
                        CustomPaint(painter: _VignettePainter()),
                        _buildScanOverlay(),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: scanning ? 2 : 3,
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: AnimatedSwitcher(
                      duration: UniYouthMotion.respect(
                        context,
                        UniYouthMotion.component,
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(scanning),
                        child: scanning
                            ? _buildHintPanel()
                            : _buildResultPanel(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: content,
    );
  }

  // ── Scan Overlay ───────────────────────────────────────────────────────────
  Widget _buildScanOverlay() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = _scanFrameSide(constraints.biggest);
        return Center(
          child: Semantics(
            label: 'Đưa mã QR vào giữa khung quét',
            child: AnimatedBuilder(
              animation: _pulseAnim,
              builder: (context, _) => Container(
                width: side,
                height: side,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _kCyan.withValues(
                      alpha: reduceMotion ? 1 : .65 + .35 * _pulseAnim.value,
                    ),
                    width: 2,
                  ),
                ),
                child: Stack(
                  children: [
                    if (!reduceMotion)
                      Align(
                        alignment: Alignment(0, -.76 + 1.52 * _pulseAnim.value),
                        child: Container(
                          height: 2,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Color(0xFFA7FFEB),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    for (final alignment in const [
                      Alignment.topLeft,
                      Alignment.topRight,
                      Alignment.bottomLeft,
                      Alignment.bottomRight,
                    ])
                      Align(
                        alignment: alignment,
                        child: _ScanCorner(alignment: alignment),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Bottom Panel ───────────────────────────────────────────────────────────
  _QrPhasePresentation _phasePresentation() {
    switch (_phase) {
      case QrCheckInPhase.preparing:
        return const _QrPhasePresentation(
          title: 'Đang chuẩn bị',
          message:
              'Ứng dụng đang kiểm tra quyền camera và khởi tạo phiên quét.',
          icon: Icons.tune_rounded,
          color: _kBlueMid,
        );
      case QrCheckInPhase.scanning:
        return _QrPhasePresentation(
          title: 'Quét mã QR',
          message: widget.enableFaceVerification
              ? 'Quét mã QR để bắt đầu. Sau đó ứng dụng sẽ lấy GPS và mở camera trước để chụp khuôn mặt.'
              : 'Hướng camera vào mã QR điểm danh. Sau khi quét xong, ứng dụng sẽ tự lấy GPS và gửi điểm danh.',
          icon: Icons.qr_code_scanner_rounded,
          color: _kBlueMid,
        );
      case QrCheckInPhase.resolving:
        return _QrPhasePresentation(
          title: _isResolvingLocation
              ? 'Đang lấy vị trí GPS'
              : 'Đang kiểm tra thông tin điểm danh',
          message: _isResolvingLocation
              ? 'Giữ điện thoại đứng yên trong vài giây để GPS ổn định trước khi gửi điểm danh.'
              : 'Mã QR đã được ghi nhận. Ứng dụng đang kiểm tra điều kiện điểm danh.',
          icon: _isResolvingLocation
              ? Icons.location_searching_rounded
              : Icons.sync_rounded,
          color: _kBlueMid,
        );
      case QrCheckInPhase.faceRequired:
        return _QrPhasePresentation(
          title: 'Cần chụp khuôn mặt',
          message: _faceCaptureErrorMessage ?? 'Giữ khuôn mặt ở giữa khung, chỉ một người trong ảnh và tránh ngược sáng trước khi chụp lại.',
          icon: Icons.face_retouching_natural_rounded,
          color: _kWarn,
        );
      case QrCheckInPhase.submitting:
        return const _QrPhasePresentation(
          title: 'Đang gửi điểm danh',
          message: 'Ứng dụng đã có đủ dữ liệu và đang gửi yêu cầu điểm danh lên hệ thống.',
          icon: Icons.send_rounded,
          color: _kBlueMid,
        );
      case QrCheckInPhase.succeeded:
        final valid = _state.checkInResult?.isValid == true;
        return _QrPhasePresentation(
          title: valid ? 'Điểm danh thành công' : 'Điểm danh chưa hợp lệ',
          message: 'Kết quả đang được mở. Bạn không cần thao tác thêm.',
          icon: valid ? Icons.check_circle_rounded : Icons.info_outline_rounded,
          color: valid ? _kSuccess : _kWarn,
        );
      case QrCheckInPhase.recoverableError:
        return _QrPhasePresentation(
          title:
              _checkInErrorTitle ??
              (_faceCaptureErrorMessage != null
                  ? 'Cần chụp lại khuôn mặt'
                  : 'Có thể thử lại'),
          message:
              _locationErrorMessage ??
              _faceCaptureErrorMessage ??
              _checkInErrorMessage ??
              'Bạn có thể xử lý tại màn hình này và thử lại ngay.',
          icon: Icons.refresh_rounded,
          color: _kWarn,
        );
      case QrCheckInPhase.hardError:
        return _QrPhasePresentation(
          title: _checkInErrorTitle ?? 'Không thể tiếp tục điểm danh',
          message:
              _checkInErrorMessage ??
              'Mã QR hoặc trạng thái sự kiện hiện không cho phép điểm danh.',
          icon: Icons.block_rounded,
          color: _kError,
        );
    }
  }

  String? _phaseGuidance() {
    if (_phase == QrCheckInPhase.faceRequired ||
        _faceCaptureErrorMessage != null) {
      return 'Đưa mặt vào giữa khung, bỏ vật che mặt nếu có và giữ máy ổn định trước khi chụp lại.';
    }

    switch (_locationIssueType) {
      case _LocationIssueType.permissionDenied:
        return 'Ứng dụng cần quyền vị trí để xác nhận bạn đang ở trong phạm vi điểm danh.';
      case _LocationIssueType.permissionBlocked:
        return 'Mở cài đặt quyền vị trí để cho phép ứng dụng truy cập GPS.';
      case _LocationIssueType.serviceDisabled:
        return 'Bật GPS của thiết bị rồi quay lại màn hình này để thử lại.';
      case _LocationIssueType.unknown:
        return 'Kiểm tra kết nối GPS hoặc mạng rồi thử lại.';
      case null:
        break;
    }

    if (_isCheckInRateLimited) {
      return 'Bạn cần chờ hết thời gian đếm ngược rồi mới gửi lại điểm danh.';
    }

    if (_phase == QrCheckInPhase.hardError) {
      return 'Hãy quét mã QR khác hoặc liên hệ ban tổ chức nếu bạn cho rằng đây là lỗi hệ thống.';
    }

    if (_phase == QrCheckInPhase.recoverableError) {
      return 'Bạn có thể xử lý theo hướng dẫn bên dưới và thử lại ngay trên màn hình này.';
    }

    return null;
  }

  Widget _buildPhaseSummaryCard() {
    final presentation = _phasePresentation();
    final guidance = _phaseGuidance();
    final isLoading =
        _phase == QrCheckInPhase.preparing ||
        _phase == QrCheckInPhase.resolving ||
        _phase == QrCheckInPhase.submitting;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: presentation.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: presentation.color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isLoading)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: presentation.color,
                  ),
                )
              else
                Icon(presentation.icon, color: presentation.color, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  presentation.title,
                  style: TextStyle(
                    color: presentation.color,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            presentation.message,
            style: const TextStyle(
              color: _kTextDark,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (guidance != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.tips_and_updates_outlined,
                    color: presentation.color,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      guidance,
                      style: const TextStyle(
                        color: _kTextMid,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHintPanel() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.qr_code_scanner_rounded, color: _kBlue, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Đưa mã QR vào khung',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                widget.enableFaceVerification
                    ? 'Sau khi quét, ứng dụng kiểm tra GPS và hướng dẫn chụp mặt.'
                    : 'Sau khi quét, ứng dụng kiểm tra vị trí GPS.',
                style: const TextStyle(color: _kTextMid, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _locationStatusText() {
    final accuracy = _capturedLocation?.accuracyMeters;
    final validAccuracy =
        accuracy != null && accuracy.isFinite && accuracy >= 0;
    return validAccuracy
        ? 'Đã lấy GPS · sai số ước tính ${accuracy.round()} m. Hệ thống đang đối chiếu phạm vi.'
        : 'Đã lấy vị trí. Hệ thống sẽ kiểm tra phạm vi điểm danh.';
  }

  Widget _buildResultPanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // QR confirmed chip
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: _kBlueLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _kBlueSky.withValues(alpha: 0.4)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.qr_code_rounded, color: _kBlue, size: 14),
              SizedBox(width: 6),
              Text(
                'Đã quét mã QR',
                style: TextStyle(
                  color: _kBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),

        _buildPhaseSummaryCard(),
        if (_capturedLocation != null &&
            _phase != QrCheckInPhase.submitting &&
            _phase != QrCheckInPhase.succeeded)
          _buildStatusRow(
            icon: Icons.my_location_rounded,
            text: _locationStatusText(),
            color: _kSuccess,
          ),
        if (_phase == QrCheckInPhase.faceRequired && !_isCapturingFace)
          _buildPrimaryActionButton(
            label: 'Mở camera trước',
            onTap: _retryCheckIn,
            color: _kBlue,
          ),
        if (_phase == QrCheckInPhase.recoverableError &&
            _locationErrorMessage != null)
          _buildLocationErrorPanel(),
        if (_phase == QrCheckInPhase.recoverableError &&
            _faceCaptureErrorMessage != null)
          _buildFaceRetryPanel(),
        if (_phase == QrCheckInPhase.recoverableError &&
            _locationErrorMessage == null &&
            _faceCaptureErrorMessage == null &&
            _checkInErrorMessage != null)
          _buildCheckInErrorPanel(isHardError: false),
        if (_phase == QrCheckInPhase.hardError && _checkInErrorMessage != null)
          _buildCheckInErrorPanel(isHardError: true),
        if (_phase == QrCheckInPhase.resolving && _capturedLocation != null)
          _buildStatusRow(
            icon: Icons.sync_rounded,
            text: 'Đã đủ dữ liệu. Ứng dụng đang chuẩn bị gửi điểm danh...',
            color: _kBlueMid,
            isLoading: true,
          ),

        const SizedBox(height: 12),

        // Scan again
        GestureDetector(
          onTap: _scanAgain,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(
              color: _kBlueLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kBlueSky.withValues(alpha: 0.5)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code_scanner_rounded, color: _kBlue, size: 17),
                SizedBox(width: 8),
                Text(
                  'Quét mã QR khác',
                  style: TextStyle(
                    color: _kBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRow({
    required IconData icon,
    required String text,
    required Color color,
    bool isLoading = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          if (isLoading)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(icon, color: color, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaceRetryPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatusRow(
          icon: Icons.camera_front_rounded,
          text: _faceCaptureErrorMessage!,
          color: _kWarn,
        ),
        _buildPrimaryActionButton(
          label: 'Chụp lại ảnh khuôn mặt',
          onTap: _retryCheckIn,
          color: _kBlue,
        ),
      ],
    );
  }

  Widget _buildCheckInErrorPanel({required bool isHardError}) {
    final color = isHardError ? _kError : _kWarn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatusRow(
          icon: isHardError ? Icons.block_rounded : Icons.error_outline_rounded,
          text: _checkInErrorTitle ?? 'Lỗi điểm danh',
          color: color,
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            _checkInErrorMessage!,
            style: TextStyle(
              color: color.withValues(alpha: 0.8),
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ),
        if (!isHardError)
          _buildPrimaryActionButton(
            label: _isCheckInRateLimited
                ? RateLimitPolicy.retryLabel(seconds: _checkInCooldownSeconds)
                : 'Thử lại điểm danh',
            onTap: _isCheckInRateLimited ? null : _retryCheckIn,
            color: _isCheckInRateLimited ? _kTextMid : _kBlue,
            backgroundColor: _isCheckInRateLimited ? _kBlueLight : _kErrorBg,
          ),
      ],
    );
  }

  Widget _buildPrimaryActionButton({
    required String label,
    required VoidCallback? onTap,
    required Color color,
    Color? backgroundColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.7 : 1,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 2, bottom: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: backgroundColor ?? _kBlueLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationErrorPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatusRow(
          icon: Icons.location_off_rounded,
          text: _locationErrorMessage ?? 'Không lấy được vị trí',
          color: _kWarn,
        ),
        const SizedBox(height: 6),
        if (_locationIssueType == _LocationIssueType.permissionDenied ||
            _locationIssueType == _LocationIssueType.unknown)
          _SmallButton(label: 'Thử lại', onTap: _retryLocationCapture),
        if (_locationIssueType == _LocationIssueType.permissionBlocked)
          _SmallButton(
            label: 'Mở cài đặt quyền vị trí',
            onTap: () => widget.locationPermissionService.openSettings(),
          ),
        if (_locationIssueType == _LocationIssueType.serviceDisabled)
          _SmallButton(
            label: 'Mở cài đặt GPS',
            onTap: () => widget.locationService.openLocationSettings(),
          ),
      ],
    );
  }

  // Permission screen ──────────────────────────────────────────────────────
  Widget _buildPermissionDeniedScreen() {
    final isPermanent =
        _cameraPermissionState == CameraPermissionState.permanentlyDenied ||
        _cameraPermissionState == CameraPermissionState.restricted;
    return Scaffold(
      backgroundColor: UniYouthTheme.canvas,
      appBar: AppBar(title: const Text('Quét mã điểm danh')),
      body: FormViewport(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: UniYouthTheme.primaryLight,
                    foregroundColor: UniYouthTheme.primary,
                    child: Icon(Icons.camera_alt_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Cần quyền camera',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  isPermanent
                      ? 'Mở cài đặt của thiết bị để cho phép UniYouth sử dụng camera.'
                      : 'Cho phép dùng camera để đọc mã QR của sự kiện.',
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: isPermanent
                      ? () => widget.cameraPermissionService.openSettings()
                      : _requestCameraPermission,
                  child: Text(isPermanent ? 'Mở cài đặt' : 'Cấp quyền camera'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Vignette with cutout ─────────────────────────────────────────────────────
double _scanFrameSide(Size size) =>
    math.min(248, math.min(size.width * .8, size.height * .38));

class _VignettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final side = _scanFrameSide(size);
    final holeL = (size.width - side) / 2;
    final holeT = (size.height - side) / 2;

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(holeL, holeT, side, side),
          const Radius.circular(20),
        ),
      )
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: 0.6));
  }

  @override
  bool shouldRepaint(_VignettePainter _) => false;
}

// ─── Scan Corner ─────────────────────────────────────────────────────────────
class _ScanCorner extends StatelessWidget {
  const _ScanCorner({required this.alignment});
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 28,
    height: 28,
    child: CustomPaint(painter: _CornerPainter(alignment: alignment)),
  );
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter({required this.alignment});
  final Alignment alignment;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _kCyan
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final isTop =
        alignment == Alignment.topLeft || alignment == Alignment.topRight;
    final isLeft =
        alignment == Alignment.topLeft || alignment == Alignment.bottomLeft;
    final double x = isLeft ? 0 : size.width;
    final double y = isTop ? 0 : size.height;
    final double dx = isLeft ? size.width * 0.65 : -size.width * 0.65;
    final double dy = isTop ? size.height * 0.65 : -size.height * 0.65;
    canvas.drawLine(Offset(x, y), Offset(x + dx, y), paint);
    canvas.drawLine(Offset(x, y), Offset(x, y + dy), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter _) => false;
}

// ─── Small Button ─────────────────────────────────────────────────────────────
class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: _kBlueLight,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _kBlueSky.withValues(alpha: 0.5)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: _kBlue,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ─── Data classes ─────────────────────────────────────────────────────────────
enum _LocationIssueType {
  permissionDenied,
  permissionBlocked,
  serviceDisabled,
  unknown,
}

class _QrPhasePresentation {
  const _QrPhasePresentation({
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color color;
}
