class AttendanceQrScanPageArgs {
  const AttendanceQrScanPageArgs({
    this.popOnSuccess = false,
    this.enableFaceVerification = false,
    this.expectedEventId,
  });

  final bool popOnSuccess;
  final bool enableFaceVerification;
  final int? expectedEventId;
}
