import 'package:flutter/material.dart';

import 'uniyouth_motion.dart';
import 'uniyouth_theme.dart';

class FormViewport extends StatelessWidget {
  const FormViewport({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(24, 24, 24, 32),
    this.recoveryStep,
  });

  final Widget child;
  final EdgeInsets padding;
  final int? recoveryStep;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (recoveryStep case final step?) ...[
                  Semantics(
                    label: 'Bước $step trên 3',
                    child: Row(
                      children: [
                        for (final (index, title) in const [
                          'Tài khoản',
                          'Xác minh',
                          'Mật khẩu',
                        ].indexed)
                          Expanded(
                            child: Semantics(
                              selected: index + 1 == step,
                              child: AnimatedContainer(
                                duration: UniYouthMotion.respect(
                                  context,
                                  UniYouthMotion.component,
                                ),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  color: index + 1 == step
                                      ? UniYouthTheme.lilacSurface
                                      : Colors.white,
                                  border: Border.fromBorderSide(
                                    BorderSide(
                                      color: index + 1 == step
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                          : Theme.of(
                                              context,
                                            ).colorScheme.outlineVariant,
                                      width: 1,
                                    ),
                                  ),
                                ),
                                child: Text(title, textAlign: TextAlign.center),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
