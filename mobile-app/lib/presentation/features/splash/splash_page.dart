import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../shared/uniyouth_theme.dart';

import '../../../domain/usecases/auth/bootstrap_auth_usecase.dart';
import '../../../domain/usecases/auth/check_api_health_usecase.dart';
import '../../../domain/usecases/auth/login_usecase.dart';
import '../auth/state/auth_provider.dart';
import '../auth/state/auth_state.dart';
import '../../shared/mappers/notification_error_ui_mapper.dart';
import '../../app/router/app_routes.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({
    super.key,
    required this.loginUseCase,
    required this.bootstrapAuthUseCase,
    required this.checkApiHealthUseCase,
    required this.onAuthenticatedTokenSync,
    required this.consumeNotificationPermissionDeniedHint,
  });

  final LoginUseCase loginUseCase;
  final BootstrapAuthUseCase bootstrapAuthUseCase;
  final CheckApiHealthUseCase checkApiHealthUseCase;
  final Future<bool> Function() onAuthenticatedTokenSync;
  final bool Function() consumeNotificationPermissionDeniedHint;

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exitController;
  late final Animation<double> _exitOpacity;
  bool _isNavigationScheduled = false;
  bool _isBootstrapping = false;
  String? _healthCheckErrorMessage;
  late final AuthNotifierDependencies _authDependencies;

  @override
  void initState() {
    super.initState();
    _authDependencies = AuthNotifierDependencies(
      loginUseCase: widget.loginUseCase,
      onAuthenticatedTokenSync: widget.onAuthenticatedTokenSync,
      consumeNotificationPermissionDeniedHint:
          widget.consumeNotificationPermissionDeniedHint,
    );

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _exitOpacity = ReverseAnimation(_exitController);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_bootstrap());
    });
  }

  @override
  void dispose() {
    _exitController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    if (_isBootstrapping) {
      return;
    }
    _isBootstrapping = true;
    if (_healthCheckErrorMessage != null && mounted) {
      setState(() {
        _healthCheckErrorMessage = null;
      });
    }

    final isHealthy = await widget.checkApiHealthUseCase().timeout(
      const Duration(seconds: 8),
      onTimeout: () => false,
    );

    if (!mounted) {
      _isBootstrapping = false;
      return;
    }

    if (!isHealthy) {
      setState(() {
        _healthCheckErrorMessage =
            'Không thể kết nối tới máy chủ. Vui lòng kiểm tra mạng và thử lại.';
      });
      _isBootstrapping = false;
      return;
    }

    final notifier = ref.read(
      authNotifierByDependenciesProvider(_authDependencies).notifier,
    );
    await notifier.bootstrap(
      loadStatus: () async {
        final status = await widget.bootstrapAuthUseCase();
        if (status == AuthBootstrapResult.authenticated) {
          return AuthBootstrapUiStatus.authenticated;
        }
        return AuthBootstrapUiStatus.unauthenticated;
      },
    );
    if (!mounted) {
      _isBootstrapping = false;
      return;
    }
    _isBootstrapping = false;
    _maybeNavigate();
  }

  void _maybeNavigate() {
    if (_isNavigationScheduled) {
      return;
    }
    final authState = ref.read(
      authNotifierByDependenciesProvider(_authDependencies),
    );
    final status = authState.bootstrapStatus;
    if (status == AuthBootstrapUiStatus.initial ||
        status == AuthBootstrapUiStatus.checking) {
      return;
    }

    _isNavigationScheduled = true;
    Future<void>(() async {
      if (!mounted) return;
      if (status == AuthBootstrapUiStatus.unauthenticated) {
        await _replaceRoute(AppRoutes.login);
        return;
      }

      final notifier = ref.read(
        authNotifierByDependenciesProvider(_authDependencies).notifier,
      );
      await notifier.resolvePostAuthentication(
        onAuthenticatedTokenSync: widget.onAuthenticatedTokenSync,
        consumeNotificationPermissionDeniedHint:
            widget.consumeNotificationPermissionDeniedHint,
      );
      if (!mounted) return;

      final nextState = ref.read(
        authNotifierByDependenciesProvider(_authDependencies),
      );
      if (nextState.handledInitialNotificationNavigation) {
        return;
      }

      if (nextState.shouldPromptNotificationPermissionSettings) {
        await _showNotificationPermissionSettingsPrompt();
        if (!mounted) return;
        notifier.consumeNotificationPermissionPromptSignal();
      }

      final currentState = ref.read(
        authNotifierByDependenciesProvider(_authDependencies),
      );
      if (currentState.shouldNavigateToHome) {
        notifier.consumeNavigateToHomeSignal();
        await _replaceRoute(AppRoutes.app);
      }
    });
  }

  Future<void> _replaceRoute(String route) async {
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _exitController.forward();
    }
    if (mounted) {
      unawaited(Navigator.of(context).pushReplacementNamed(route));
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final styles = Theme.of(context).textTheme;
    final error = _healthCheckErrorMessage;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UniYouthTheme.canvas,
        body: FadeTransition(
          opacity: _exitOpacity,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: .78, end: 1),
                        curve: Curves.easeOutBack,
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 400),
                        builder: (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: UniYouthTheme.lilacSurface,
                            borderRadius: BorderRadius.all(Radius.circular(24)),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Icon(
                              Icons.school_rounded,
                              color: UniYouthTheme.violet,
                              size: 38,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'UniYouth',
                        style: styles.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Hoạt động Đoàn–Hội',
                        style: TextStyle(color: UniYouthTheme.muted),
                      ),
                      const SizedBox(height: 32),
                      if (error == null) ...[
                        if (!reduceMotion)
                          const SizedBox(
                            width: double.infinity,
                            child: LinearProgressIndicator(minHeight: 4),
                          ),
                        const SizedBox(height: 12),
                        const Text('Đang kết nối', textAlign: TextAlign.center),
                      ] else ...[
                        Semantics(
                          liveRegion: true,
                          child: Text(error, textAlign: TextAlign.center),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _isBootstrapping
                              ? null
                              : () => unawaited(_bootstrap()),
                          child: const Text('Thử lại'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.devApiConfig),
                        child: const Text('Dev API Config'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
