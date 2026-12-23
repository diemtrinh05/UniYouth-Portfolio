import 'package:flutter/material.dart';

import 'uniyouth_motion.dart';
import 'uniyouth_theme.dart';

class LoadingRows extends StatelessWidget {
  const LoadingRows({super.key, this.count = 4, this.label = 'Đang tải'});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          duration: UniYouthMotion.respect(
            context,
            const Duration(milliseconds: 600),
          ),
          tween: Tween(begin: .45, end: 1),
          curve: UniYouthMotion.enterCurve,
          builder: (_, opacity, child) =>
              Opacity(opacity: opacity, child: child),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  children: [
                    _Placeholder(width: 36, height: 36),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(
                            widthFactor: .72,
                            child: _Placeholder(height: 13),
                          ),
                          SizedBox(height: 8),
                          FractionallySizedBox(
                            widthFactor: .46,
                            child: _Placeholder(height: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.width, required this.height});
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: UniYouthTheme.primaryLight,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}
