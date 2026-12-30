import 'package:boson/core/theme/boson_spacing.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for the wishlist grid while the list loads.
class WishlistSkeleton extends StatelessWidget {
  /// Creates the wishlist skeleton.
  const WishlistSkeleton({super.key});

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _WishlistCardBone()),
              SizedBox(width: 14),
              Expanded(child: _WishlistCardBone()),
            ],
          ),
          SizedBox(height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _WishlistCardBone()),
              SizedBox(width: 14),
              Expanded(child: _WishlistCardBone()),
            ],
          ),
        ],
      ),
    );
  }
}

class _WishlistCardBone extends StatelessWidget {
  const _WishlistCardBone();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1 / 1.12,
          child: Bone(uniRadius: BosonRadii.stage),
        ),
        SizedBox(height: BosonSpacing.md),
        Bone.text(width: 120),
        SizedBox(height: BosonSpacing.sm),
        Bone.text(width: 72),
        SizedBox(height: BosonSpacing.md),
        Bone(height: BosonSpacing.touchTarget, uniRadius: BosonRadii.control),
      ],
    );
  }
}
