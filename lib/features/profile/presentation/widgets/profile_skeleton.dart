import 'package:boson/core/theme/boson_spacing.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for the Profile identity, address, and action cards.
class ProfileSkeleton extends StatelessWidget {
  /// Creates the profile skeleton.
  const ProfileSkeleton({super.key});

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
              Bone.circle(size: 76),
              SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(width: 140),
                    SizedBox(height: BosonSpacing.sm),
                    Bone.text(width: 180),
                    SizedBox(height: BosonSpacing.xs),
                    Bone.text(width: 112),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 28),
          Bone(height: 116, uniRadius: BosonRadii.stage),
          SizedBox(height: BosonSpacing.xxl),
          Bone(height: 48, uniRadius: BosonRadii.md),
          SizedBox(height: BosonSpacing.xl),
          Bone(height: 48, uniRadius: BosonRadii.md),
        ],
      ),
    );
  }
}
