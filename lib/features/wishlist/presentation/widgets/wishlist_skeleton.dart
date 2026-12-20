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
              SizedBox(width: BosonSpacing.md),
              Expanded(child: _WishlistCardBone()),
            ],
          ),
          SizedBox(height: BosonSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _WishlistCardBone()),
              SizedBox(width: BosonSpacing.md),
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
    return const Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsetsDirectional.all(BosonSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Bone(uniRadius: BosonRadii.sm),
            ),
            SizedBox(height: BosonSpacing.sm),
            Bone.text(width: 120),
            SizedBox(height: BosonSpacing.xs),
            Bone.text(width: 72),
            SizedBox(height: BosonSpacing.sm),
            Bone(height: BosonSpacing.touchTarget, uniRadius: BosonRadii.full),
          ],
        ),
      ),
    );
  }
}
