import 'package:flutter/material.dart';

import '../../../shared/uniyouth_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:permission_handler/permission_handler.dart';

import '../../../../core/network/retry_policy/rate_limit_policy.dart';
import '../../../../domain/usecases/auth/login_usecase.dart';
import '../../../app/router/app_routes.dart';
import '../../../shared/form_viewport.dart';
import '../../../shared/mappers/notification_error_ui_mapper.dart';
import '../../../shared/uniyouth_theme.dart';
import '../state/auth_provider.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({
    super.key,
    required this.loginUseCase,
    required this.onAuthenticatedTokenSync,
    required this.consumeNotificationPermissionDeniedHint,
    this.onPendingPostLoginNavigation,
  });

  final LoginUseCase loginUseCase;
  final Future<bool> Function() onAuthenticatedTokenSync;
  final bool Function() consumeNotificationPermissionDeniedHint;
  final Future<bool> Function(NavigatorState navigator)?
  onPendingPostLoginNavigation;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();

  late AuthNotifierDependencies _authDependencies;

  @override
  void initState() {
    super.initState();
    _syncAuthDependencies();
  }

  @override
  void didUpdateWidget(covariant LoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loginUseCase != widget.loginUseCase ||
        oldWidget.onAuthenticatedTokenSync != widget.onAuthenticatedTokenSync ||
        oldWidget.consumeNotificationPermissionDeniedHint !=
            widget.consumeNotificationPermissionDeniedHint) {
      _syncAuthDependencies();
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _syncAuthDependencies() {
    _authDependencies = AuthNotifierDependencies(
      loginUseCase: widget.loginUseCase,
      onAuthenticatedTokenSync: widget.onAuthenticatedTokenSync,
      consumeNotificationPermissionDeniedHint:
          widget.consumeNotificationPermissionDeniedHint,
    );
  }

  Future<void> _submit() async {
    final authState = ref.read(
      authNotifierByDependenciesProvider(_authDependencies),
    );
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || authState.isSubmitting || authState.isLoginRateLimited) {
      return;
    }

    final notifier = ref.read(
      authNotifierByDependenciesProvider(_authDependencies).notifier,
    );
    await notifier.submitLogin(
      code: _codeController.text,
      password: _passwordController.text,
      onAuthenticatedTokenSync: widget.onAuthenticatedTokenSync,
      consumeNotificationPermissionDeniedHint:
          widget.consumeNotificationPermissionDeniedHint,
    );

    if (!mounted) {
      return;
    }

    final nextState = ref.read(
      authNotifierByDependenciesProvider(_authDependencies),
    );
    if (nextState.handledInitialNotificationNavigation) {
      return;
    }

    if (nextState.shouldPromptNotificationPermissionSettings) {
      await _showNotificationPermissionSettingsPrompt();
      if (!mounted) {
        return;
      }
      notifier.consumeNotificationPermissionPromptSignal();
    }

    final handledPendingPostLoginNavigation =
        await widget.onPendingPostLoginNavigation?.call(
          Navigator.of(context),
        ) ??
        false;
    if (handledPendingPostLoginNavigation || !mounted) {
      return;
    }

    final currentState = ref.read(
      authNotifierByDependenciesProvider(_authDependencies),
    );
    if (currentState.shouldNavigateToHome) {
      notifier.consumeNavigateToHomeSignal();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacementNamed(AppRoutes.app);
    }
  }

  Future<void> _showNotificationPermissionSettingsPrompt() async {
    final shouldOpenSettings = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Quyền thông báo'),
          content: Text(
            NotificationErrorUiMapper.permissionDeniedGuidanceMessage(),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: Text(NotificationErrorUiMapper.remindLaterLabel()),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: Text(NotificationErrorUiMapper.openSettingsLabel()),
            ),
          ],
        );
      },
    );

    if (shouldOpenSettings == true) {
      await openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(
      authNotifierByDependenciesProvider(_authDependencies),
    );
    final authNotifier = ref.read(
      authNotifierByDependenciesProvider(_authDependencies).notifier,
    );

    return Scaffold(
      backgroundColor: UniYouthTheme.canvas,
      appBar: AppBar(title: const Text('UniYouth')),
      body: FormViewport(
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: UniYouthTheme.line),
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [
                        UniYouthTheme.lilacSurface,
                        UniYouthTheme.skySurface,
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      const OutcomeMark(
                        icon: Icons.school_outlined,
                        foreground: UniYouthTheme.violet,
                        background: Colors.white,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Đăng nhập',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Dùng mã sinh viên hoặc mã hội viên đã cấp.',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _buildLabel('Mã sinh viên'),
                const SizedBox(height: 8),
                _buildTextField(
                  controller: _codeController,
                  hintText: 'Nhập mã sinh viên của bạn',
                  prefixIcon: Icons.badge_outlined,
                  textInputAction: TextInputAction.next,
                  backendErrorText: authState.codeBackendError,
                  onChanged: (_) => authNotifier.clearCodeBackendError(),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Vui lòng nhập mã sinh viên'
                      : null,
                ),
                const SizedBox(height: 16),
                _buildLabel('Mật khẩu'),
                const SizedBox(height: 8),
                _buildTextField(
                  controller: _passwordController,
                  hintText: 'Nhập mật khẩu của bạn',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: authState.obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  backendErrorText: authState.passwordBackendError,
                  onChanged: (_) => authNotifier.clearPasswordBackendError(),
                  suffixIcon: IconButton(
                    tooltip: authState.obscurePassword
                        ? 'Hiện mật khẩu'
                        : 'Ẩn mật khẩu',
                    icon: AnimatedSwitcher(
                      duration: UniYouthMotion.respect(
                        context,
                        UniYouthMotion.feedback,
                      ),
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Icon(
                        authState.obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        key: ValueKey(authState.obscurePassword),
                      ),
                    ),
                    onPressed: authNotifier.toggleObscurePassword,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Vui lòng nhập mật khẩu'
                      : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.forgotPassword),
                    child: const Text('Quên mật khẩu?'),
                  ),
                ),
                if (authState.errorMessage case final message?) ...[
                  AnimatedSwitcher(
                    duration: UniYouthMotion.respect(
                      context,
                      UniYouthMotion.component,
                    ),
                    child: Semantics(
                      key: ValueKey(message),
                      liveRegion: true,
                      child: Material(
                        color: const Color(0xFFFFEDF1),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            message,
                            style: const TextStyle(color: UniYouthTheme.danger),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                ElevatedButton(
                  onPressed:
                      authState.isSubmitting || authState.isLoginRateLimited
                      ? null
                      : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: UniYouthTheme.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 52),
                  ),
                  child: authState.isSubmitting
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Đang đăng nhập',
                          ),
                        )
                      : Text(
                          authState.isLoginRateLimited
                              ? RateLimitPolicy.retryLabel(
                                  seconds: authState.loginCooldownSeconds,
                                )
                              : 'Đăng nhập',
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: UniYouthTheme.ink,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool obscureText = false,
    TextInputAction? textInputAction,
    Widget? suffixIcon,
    String? Function(String?)? validator,
    void Function(String)? onFieldSubmitted,
    String? backendErrorText,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      onChanged: onChanged,
      validator: validator,
      style: const TextStyle(
        fontSize: 15,
        color: UniYouthTheme.ink,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        errorText: backendErrorText,
        hintText: hintText,
        hintStyle: TextStyle(
          color: UniYouthTheme.ink.withValues(alpha: 0.3),
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: Icon(prefixIcon, color: UniYouthTheme.primary, size: 20),
        ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: UniYouthTheme.primary.withValues(alpha: 0.15),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: UniYouthTheme.ink.withValues(alpha: 0.1),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: UniYouthTheme.primary,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UniYouthTheme.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: UniYouthTheme.danger, width: 1.8),
        ),
        errorStyle: const TextStyle(
          fontSize: 12,
          color: UniYouthTheme.danger,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
