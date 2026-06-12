import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            color: Color.lerp(
              AppColors.surface2,
              AppColors.border,
              _ctrl.value,
            ),
          ),
        );
      },
    );
  }
}

class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  static const _boxes = [
    (56.0, 16.0),
    (120.0, 20.0),
    (88.0, 16.0),
    (200.0, 18.0),
    (72.0, 0.0),
  ];

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          for (final (h, r) in _boxes)
            if (r > 0) ...[
              SkeletonBox(
                height: h,
                borderRadius: BorderRadius.all(Radius.circular(r)),
              ),
              const SizedBox(height: 16),
            ] else
              Row(
                children: const [
                  Expanded(child: SkeletonBox(height: 72)),
                  SizedBox(width: 12),
                  Expanded(child: SkeletonBox(height: 72)),
                ],
              ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: const [
        SkeletonBox(height: 56, borderRadius: BorderRadius.all(Radius.circular(16))),
        SizedBox(height: 16),
        SkeletonBox(height: 120, borderRadius: BorderRadius.all(Radius.circular(20))),
        SizedBox(height: 16),
        SkeletonBox(height: 88, borderRadius: BorderRadius.all(Radius.circular(16))),
        SizedBox(height: 16),
        SkeletonBox(height: 200, borderRadius: BorderRadius.all(Radius.circular(18))),
        SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: SkeletonBox(height: 72)),
            SizedBox(width: 12),
            Expanded(child: SkeletonBox(height: 72)),
          ],
        ),
      ],
    );
  }
}
