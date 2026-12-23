import 'package:flutter/material.dart';

import '../uniyouth_motion.dart';

class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.message,
    this.title = 'Có lỗi xảy ra',
    this.retryLabel = 'Thử lại',
    this.onRetry,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppStatusView(
      title: title,
      message: message,
      icon: Icons.error_outline_rounded,
      isError: true,
      action: onRetry == null
          ? null
          : FilledButton.tonal(onPressed: onRetry, child: Text(retryLabel)),
    );
  }
}

class AppStatusView extends StatelessWidget {
  const AppStatusView({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.isError = false,
    this.action,
  });

  final String title;
  final String message;
  final IconData icon;
  final bool isError;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Semantics(
            liveRegion: isError,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutcomeMark(
                  key: ValueKey(icon),
                  foreground: isError ? palette.error : palette.primary,
                  background: isError
                      ? palette.errorContainer
                      : palette.primaryContainer,
                  icon: icon,
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.onSurfaceVariant,
                  ),
                ),
                if (action case final button?) ...[
                  const SizedBox(height: 14),
                  button,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
