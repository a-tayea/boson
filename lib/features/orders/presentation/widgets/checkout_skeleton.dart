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
          Bone(width: 180, height: 22, uniRadius: BosonRadii.sm),
          SizedBox(height: BosonSpacing.xl),
          Bone(height: BosonSpacing.control, uniRadius: BosonRadii.control),
          SizedBox(height: BosonSpacing.xl),
          Bone(height: 78, uniRadius: BosonRadii.control),
          SizedBox(height: BosonSpacing.xl),
          Bone(height: BosonSpacing.control, uniRadius: BosonRadii.control),
          SizedBox(height: BosonSpacing.section),
          Bone(height: 84, uniRadius: BosonRadii.lg),
          SizedBox(height: BosonSpacing.section),
          Bone(height: 120, uniRadius: BosonRadii.stage),
        ],
      ),
    );
  }
}
