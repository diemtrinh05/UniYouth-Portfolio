import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../domain/usecases/attendance/get_my_history_usecase.dart';
import '../../../app/providers/app_foundation_providers.dart';
import '../../../shared/error_widgets/app_error_view.dart';
import '../../../shared/formatters/date_time_formatter.dart';

class AttendanceCorrectionsPage extends ConsumerStatefulWidget {
  const AttendanceCorrectionsPage({super.key, this.attendance});

  final AttendanceHistoryItem? attendance;

  @override
  ConsumerState<AttendanceCorrectionsPage> createState() =>
      _AttendanceCorrectionsPageState();
}

class _AttendanceCorrectionsPageState
    extends ConsumerState<AttendanceCorrectionsPage> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _items = <Map<String, dynamic>>[];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  int? _nextBeforeId;
  int _loadVersion = 0;
  late bool _requestedValid = widget.attendance?.isValid != true;

  Dio get _dio => ref.read(dioProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load({int? beforeId}) async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/attendance/corrections/mine',
        queryParameters: {'beforeId': ?beforeId},
      );
      final data = response.data!;
      final rows = List<Map<String, dynamic>>.from(data['data'] as List);
      if (!mounted || version != _loadVersion) return;
      setState(() {
        if (beforeId == null) _items.clear();
        _items.addAll(rows);
        _nextBeforeId = data['nextBeforeId'] as int?;
      });
    } catch (_) {
      if (mounted && version == _loadVersion) {
        setState(() => _error = 'Không tải được yêu cầu. Hãy thử lại.');
      }
    } finally {
      if (mounted && version == _loadVersion) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final attendance = widget.attendance;
    if (_sending || attendance == null || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _sending = true);
    try {
      await _dio.post<void>(
        '/api/attendance/corrections',
        data: {
          'attendanceId': attendance.attendanceId,
          'requestedValidity': _requestedValid,
          'reason': _reason.text.trim(),
        },
      );
      if (!mounted) return;
      _reason.clear();
      _show('Đã gửi yêu cầu điều chỉnh.');
      await _load();
    } on DioException catch (error) {
      if (!mounted) return;
      final payload = error.response?.data;
      final message = payload is Map
          ? payload['message'] ?? payload['detail']
          : null;
      _show(
        message is String && error.response?.statusCode == 409
            ? message
            : 'Không gửi được yêu cầu. Hãy thử lại.',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _show(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final attendance = widget.attendance;
    return Scaffold(
      appBar: AppBar(title: const Text('Điều chỉnh điểm danh')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: _items.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (attendance != null) _buildForm(attendance),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Yêu cầu của tôi',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              );
            }
            if (index > _items.length) return _buildFooter();
            return _buildRow(_items[index - 1]);
          },
        ),
      ),
    );
  }

  Widget _buildRow(Map<String, dynamic> row) {
    final status = switch (row['status']) {
      1 => 'Đã duyệt',
      2 => 'Từ chối',
      _ => 'Chờ xử lý',
    };
    final desired = row['requestedValidity'] == true
        ? 'hợp lệ'
        : 'không hợp lệ';
    final createdAt = DateTime.tryParse(row['createdAt']?.toString() ?? '');
    final reason = row['reason'];
    final response = row['response'];
    final oldPoints = row['previousPoints'];
    final newPoints = row['updatedPoints'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row['eventName']?.toString() ?? ''),
            Text(status),
            Text('Đề nghị · $desired'),
            if (createdAt != null)
              Text(DateTimeFormatter.formatDateTime(createdAt.toLocal())),
            Text('Lý do gửi · $reason'),
            if (response is String) Text('Phản hồi · $response'),
            if (newPoints != null) Text('Điểm · $oldPoints → $newPoints'),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Đang tải yêu cầu'),
        ),
      );
    }
    if (_error != null) return AppErrorView(message: _error!, onRetry: _load);
    if (_items.isEmpty) return const Text('Bạn chưa có yêu cầu điều chỉnh.');
    if (_nextBeforeId != null) {
      return OutlinedButton(
        onPressed: () => _load(beforeId: _nextBeforeId),
        child: const Text('Yêu cầu cũ hơn'),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildForm(AttendanceHistoryItem attendance) => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(attendance.eventName ?? 'Lượt điểm danh'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            _requestedValid
                ? 'Đề nghị đổi sang hợp lệ'
                : 'Đề nghị đổi sang không hợp lệ',
          ),
          value: _requestedValid,
          onChanged: _sending
              ? null
              : (value) => setState(() => _requestedValid = value),
        ),
        TextFormField(
          controller: _reason,
          decoration: const InputDecoration(labelText: 'Lý do điều chỉnh'),
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Nhập lý do điều chỉnh.'
              : null,
        ),
        FilledButton(
          onPressed: _sending || attendance.isValid == _requestedValid
              ? null
              : _send,
          child: Text(_sending ? 'Đang gửi…' : 'Gửi yêu cầu'),
        ),
      ],
    ),
  );
}
