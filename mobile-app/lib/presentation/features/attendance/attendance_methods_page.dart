import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/router/app_routes.dart';
import '../../shared/uniyouth_motion.dart';
import '../../shared/uniyouth_theme.dart';

class AttendanceMethodsPage extends StatelessWidget {
  const AttendanceMethodsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Điểm danh')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Text('Chọn cách bắt đầu', style: text.headlineSmall),
                const SizedBox(height: 16),
                Material(
                  color: UniYouthTheme.primaryLight,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.attendanceQrScan);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const OutcomeMark(
                            icon: Icons.qr_code_scanner_rounded,
                            foreground: UniYouthTheme.primary,
                            background: Colors.white,
                          ),
                          const SizedBox(height: 14),
                          Text('Mã QR sự kiện', style: text.titleLarge),
                          const SizedBox(height: 4),
                          const Text('Dùng mã QR do ban tổ chức cung cấp.'),
                          const SizedBox(height: 16),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: Text('Mở máy quét')),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text('Sau khi quét', style: text.titleMedium),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.my_location_rounded,
                    color: UniYouthTheme.teal,
                  ),
                  title: Text('Kiểm tra vị trí GPS'),
                  subtitle: Text(
                    'Ứng dụng đối chiếu vị trí theo yêu cầu của sự kiện.',
                  ),
                ),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.history_rounded,
                    color: UniYouthTheme.violet,
                  ),
                  title: Text('Lịch sử điểm danh'),
                  subtitle: Text('Kết quả xuất hiện sau khi hệ thống xử lý.'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
