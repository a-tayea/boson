import 'package:boson/core/theme/boson_spacing.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for the Edit Profile form card.
class EditProfileSkeleton extends StatelessWidget {
  /// Creates the edit-profile skeleton.
  const EditProfileSkeleton({super.key});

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Bone.text(width: 72),
                  SizedBox(height: BosonSpacing.xs),
                  Bone(height: 48),
                  SizedBox(height: BosonSpacing.lg),
                  Bone.text(width: 96),
                  SizedBox(height: BosonSpacing.xs),
                  Bone(height: 48),
                  SizedBox(height: BosonSpacing.lg),
                  Bone.text(width: 88),
                  SizedBox(height: BosonSpacing.xs),
                  Bone(height: 72),
                  SizedBox(height: BosonSpacing.lg),
                  Bone.text(width: 40),
                  SizedBox(height: BosonSpacing.xs),
                  Bone(height: 48),
                  SizedBox(height: BosonSpacing.lg),
                  Bone.text(width: 104),
                  SizedBox(height: BosonSpacing.xs),
                  Bone(height: 48),
                  SizedBox(height: BosonSpacing.lg),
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
