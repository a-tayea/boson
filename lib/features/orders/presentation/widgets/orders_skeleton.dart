import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Shape-matched stand-in for the orders list.
class OrdersListSkeleton extends StatelessWidget {
  /// Creates the list skeleton.
  const OrdersListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      child: ListView.separated(
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.lg,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(height: BosonSpacing.md),
        itemBuilder: (_, _) => const _OrderCardBone(),
      ),
    );
  }
}

/// Footer bones while the next history page is in flight.
class OrdersLoadMoreSkeleton extends StatelessWidget {
  /// Creates the load-more footer skeleton.
  const OrdersLoadMoreSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).loadingMoreOrders,
      child: const ExcludeSemantics(
        child: Skeletonizer(
          child: Padding(
            padding: EdgeInsetsDirectional.only(top: BosonSpacing.md),
            child: _OrderCardBone(),
          ),
        ),
      ),
    );
  }
}

/// Shape-matched stand-in for order details.
class OrderDetailsSkeleton extends StatelessWidget {
  /// Creates the details skeleton.
  const OrderDetailsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Skeletonizer(
      child: Padding(
        padding: EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Bone.text(width: 180),
            SizedBox(height: BosonSpacing.sm),
            Bone.text(width: 120),
            SizedBox(height: BosonSpacing.lg),
            Bone(height: 48),
            SizedBox(height: BosonSpacing.lg),
            Bone(height: 120),
            SizedBox(height: BosonSpacing.lg),
            Bone(height: 88),
          ],
        ),
      ),
    );
  }
}

class _OrderCardBone extends StatelessWidget {
  const _OrderCardBone();

  @override
  Widget build(BuildContext context) {
    return const Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Bone.text(width: 140),
            SizedBox(height: BosonSpacing.sm),
            Bone.text(width: 88),
            SizedBox(height: BosonSpacing.md),
            Row(
              children: [
                Bone.square(size: 48),
                SizedBox(width: BosonSpacing.sm),
                Bone.square(size: 48),
              ],
            ),
            SizedBox(height: BosonSpacing.md),
            Bone.text(width: 96),
          ],
        ),
      ),
    );
  }
}
