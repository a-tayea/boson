import 'package:boson/core/theme/boson_spacing.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for the cart while the first load runs.
class CartSkeleton extends StatelessWidget {
  /// Creates the cart skeleton.
  const CartSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      child: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        children: const [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Bone(width: 104, height: 36, uniRadius: 10),
              SizedBox(width: BosonSpacing.md),
              Bone.text(width: 64),
            ],
          ),
          SizedBox(height: BosonSpacing.xxl),
          _LineBone(),
          SizedBox(height: 40),
          _LineBone(),
          SizedBox(height: 40),
          Bone(height: 190, uniRadius: BosonRadii.panel),
        ],
      ),
    );
  }
}

class _LineBone extends StatelessWidget {
  const _LineBone();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Bone(width: 104, height: 104, uniRadius: BosonRadii.lg),
        SizedBox(width: BosonSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Bone.text(width: 140),
              SizedBox(height: BosonSpacing.sm),
              Bone.text(width: 96),
              SizedBox(height: BosonSpacing.md),
              Bone.text(width: 72),
            ],
          ),
        ),
      ],
    );
  }
}
