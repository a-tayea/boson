import 'package:boson/core/theme/boson_spacing.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for checkout while cart, profile, or total loads.
class CheckoutSkeleton extends StatelessWidget {
  /// Creates the checkout skeleton.
  const CheckoutSkeleton({super.key});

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
          Bone(width: 160, height: 20),
          SizedBox(height: BosonSpacing.md),
          Bone(height: 48),
          SizedBox(height: BosonSpacing.md),
          Bone(height: 72),
          SizedBox(height: BosonSpacing.md),
          Bone(height: 48),
          SizedBox(height: BosonSpacing.lg),
          Bone(height: 88),
          SizedBox(height: BosonSpacing.lg),
          Bone(height: 120),
        ],
      ),
    );
  }
}
