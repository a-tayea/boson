import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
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

  /// True on Home, where the category row sits above the featured product.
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
                      const Bone(width: 116, height: 26, uniRadius: 8),
                      const SizedBox(height: BosonSpacing.pageMargin),
                      const Bone(
                        width: double.infinity,
                        height: BosonSpacing.control,
                        uniRadius: BosonRadii.control,
                      ),
                      const SizedBox(height: 34),
                      const Bone(width: 190, height: 22, uniRadius: 8),
                      const SizedBox(height: BosonSpacing.lg),
                      const Row(
                        children: [
                          Expanded(child: Bone(height: 124, uniRadius: 18)),
                          SizedBox(width: 10),
                          Expanded(child: Bone(height: 124, uniRadius: 18)),
                          SizedBox(width: 10),
                          Expanded(child: Bone(height: 124, uniRadius: 18)),
                        ],
                      ),
                      const SizedBox(height: BosonSpacing.section),
                    ],
                    if (showsHeading)
                      const Bone(width: 170, height: 22, uniRadius: 8),
                    if (showsCategories) ...[
                      const SizedBox(height: BosonSpacing.lg),
                      const Skeleton.keep(
                        child: _LoadingStage(
                          aspectRatio: 1,
                          borderRadius: BorderRadius.all(
                            Radius.circular(BosonRadii.xl),
                          ),
                        ),
                      ),
                      const SizedBox(height: BosonSpacing.lg),
                    ],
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
                  padding: EdgeInsetsDirectional.only(bottom: 28),
                  child: _CardBoneRow(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A stage with the particle circling where the photo will be.
class _LoadingStage extends StatelessWidget {
  const _LoadingStage({required this.aspectRatio, required this.borderRadius});

  final double aspectRatio;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: borderRadius,
        ),
        child: const Center(
          child: BosonOrbit(size: 64, period: Duration(milliseconds: 1600)),
        ),
      ),
    );
  }
}

class _CardBoneRow extends StatelessWidget {
  const _CardBoneRow();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _CardBone()),
        SizedBox(width: 14),
        Expanded(child: _CardBone()),
      ],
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
          aspectRatio: 1 / 1.12,
          child: Bone(uniRadius: BosonRadii.stage),
        ),
        SizedBox(height: BosonSpacing.md),
        Bone.text(width: 120),
        SizedBox(height: BosonSpacing.sm),
        Bone.text(width: 88),
        SizedBox(height: BosonSpacing.sm),
        Bone.text(width: 72),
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
          0,
          BosonSpacing.pageMargin,
          BosonSpacing.xxl,
        ),
        child: _CardBoneRow(),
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
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LoadingStage(
          aspectRatio: 1.08,
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(BosonRadii.sheet),
          ),
        ),
        Skeletonizer(
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              BosonSpacing.xl,
              BosonSpacing.pageMargin,
              BosonSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Bone.text(width: 140),
                SizedBox(height: BosonSpacing.lg),
                Bone(width: 240, height: 28, uniRadius: 8),
                SizedBox(height: BosonSpacing.md),
                Bone(width: 150, height: 26, uniRadius: 8),
                SizedBox(height: BosonSpacing.xxl),
                Bone.multiText(lines: 4),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
