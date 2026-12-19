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
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsetsDirectional.all(BosonSpacing.lg),
              child: Row(
                children: [
                  Bone.circle(size: 56),
                  SizedBox(width: BosonSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Bone.text(width: 140),
                        SizedBox(height: BosonSpacing.xs),
                        Bone.text(width: 180),
                        SizedBox(height: BosonSpacing.xs),
                        Bone.text(width: 112),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: BosonSpacing.lg),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsetsDirectional.all(BosonSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone.text(width: 160),
                  SizedBox(height: BosonSpacing.sm),
                  Bone.text(width: 220),
                  SizedBox(height: BosonSpacing.xs),
                  Bone.text(width: 96),
                ],
              ),
            ),
          ),
          SizedBox(height: BosonSpacing.lg),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsetsDirectional.all(BosonSpacing.lg),
              child: Column(
                children: [
                  Bone(height: 48),
                  SizedBox(height: BosonSpacing.md),
                  Bone(height: 48),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
