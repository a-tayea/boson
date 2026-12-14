import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for a catalog list while the first load runs.
class CatalogListSkeleton extends StatelessWidget {
  /// Creates a skeleton. [showsCategories] is the home layout.
  const CatalogListSkeleton({
    required this.showsCategories,
    this.showsHeading = true,
    super.key,
  });

  /// True on Home, where the category row sits above the grid.
  final bool showsCategories;

  /// True when a heading bone sits above the grid.
  final bool showsHeading;

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      child: CustomScrollView(
        slivers: [
          if (showsCategories || showsHeading)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  BosonSpacing.pageMargin,
                  BosonSpacing.lg,
                  BosonSpacing.pageMargin,
                  BosonSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showsCategories) ...[
                      const Bone(width: 96, height: 24),
                      const SizedBox(height: BosonSpacing.lg),
                      const Bone(
                        height: BosonSpacing.touchTarget,
                        uniRadius: BosonRadii.full,
                      ),
                      const SizedBox(height: BosonSpacing.xl),
                      const Bone.text(width: 180),
                      const SizedBox(height: BosonSpacing.md),
                      const Row(
                        children: [
                          Expanded(
                            child: Bone(height: 88, uniRadius: BosonRadii.lg),
                          ),
                          SizedBox(width: BosonSpacing.md),
                          Expanded(
                            child: Bone(height: 88, uniRadius: BosonRadii.lg),
                          ),
                          SizedBox(width: BosonSpacing.md),
                          Expanded(
                            child: Bone(height: 88, uniRadius: BosonRadii.lg),
                          ),
                        ],
                      ),
                      const SizedBox(height: BosonSpacing.xl),
                    ],
                    if (showsHeading) const Bone.text(width: 160),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              0,
              BosonSpacing.pageMargin,
              BosonSpacing.xl,
            ),
            sliver: SliverList.builder(
              itemCount: 3,
              itemBuilder: (context, index) {
                return const Padding(
                  padding: EdgeInsetsDirectional.only(bottom: BosonSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _CardBone()),
                      SizedBox(width: BosonSpacing.md),
                      Expanded(child: _CardBone()),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CardBone extends StatelessWidget {
  const _CardBone();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Bone(uniRadius: BosonRadii.lg),
        ),
        SizedBox(height: BosonSpacing.md),
        Bone.text(width: 120),
        SizedBox(height: BosonSpacing.sm),
        Bone.text(width: 72),
        SizedBox(height: BosonSpacing.sm),
        Bone.text(width: 88),
      ],
    );
  }
}

/// Two card bones under a list while the next page is in flight.
class CatalogLoadMoreSkeleton extends StatelessWidget {
  /// Creates the load-more footer skeleton.
  const CatalogLoadMoreSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).loadingMoreResults,
      child: const ExcludeSemantics(child: _LoadMoreBones()),
    );
  }
}

class _LoadMoreBones extends StatelessWidget {
  const _LoadMoreBones();

  @override
  Widget build(BuildContext context) {
    return const Skeletonizer(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.md,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _CardBone()),
            SizedBox(width: BosonSpacing.md),
            Expanded(child: _CardBone()),
          ],
        ),
      ),
    );
  }
}

/// Shape-matched stand-in for product details.
class ProductDetailsSkeleton extends StatelessWidget {
  /// Creates the details skeleton.
  const ProductDetailsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Skeletonizer(
      child: Padding(
        padding: EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Bone(uniRadius: BosonRadii.lg),
            ),
            SizedBox(height: BosonSpacing.lg),
            Bone.text(width: 220),
            SizedBox(height: BosonSpacing.sm),
            Bone.text(width: 96),
            SizedBox(height: BosonSpacing.sm),
            Bone.text(width: 140),
            SizedBox(height: BosonSpacing.xl),
            Bone.multiText(lines: 4),
          ],
        ),
      ),
    );
  }
}
