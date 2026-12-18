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
          BosonSpacing.lg,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        children: const [
          Row(
            children: [
              Bone.text(width: 72),
              SizedBox(width: BosonSpacing.sm),
              Bone.text(width: 64),
            ],
          ),
          SizedBox(height: BosonSpacing.lg),
          _LineBone(),
          SizedBox(height: BosonSpacing.md),
          _LineBone(),
          SizedBox(height: BosonSpacing.lg),
          Bone(height: 148, uniRadius: BosonRadii.lg),
        ],
      ),
    );
  }
}

class _LineBone extends StatelessWidget {
  const _LineBone();

  @override
  Widget build(BuildContext context) {
    return const Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsetsDirectional.all(BosonSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Bone(width: 96, height: 96, uniRadius: BosonRadii.md),
            SizedBox(width: BosonSpacing.md),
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
        ),
      ),
    );
  }
}
