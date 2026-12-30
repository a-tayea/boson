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
        separatorBuilder: (_, _) => const SizedBox(height: 40),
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
            Bone(width: 200, height: 28, uniRadius: BosonRadii.sm),
            SizedBox(height: BosonSpacing.md),
            Bone.text(width: 140),
            SizedBox(height: BosonSpacing.xl),
            Bone(width: double.infinity, height: 48, uniRadius: BosonRadii.md),
            SizedBox(height: BosonSpacing.section),
            Bone(
              width: double.infinity,
              height: 120,
              uniRadius: BosonRadii.stage,
            ),
            SizedBox(height: BosonSpacing.section),
            Bone(
              width: double.infinity,
              height: 160,
              uniRadius: BosonRadii.stage,
            ),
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
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Bone.text(width: 140),
        SizedBox(height: BosonSpacing.sm),
        Bone.text(width: 88),
        SizedBox(height: 14),
        Row(
          children: [
            Bone(width: 60, height: 60, uniRadius: BosonRadii.md),
            SizedBox(width: BosonSpacing.sm),
            Bone(width: 60, height: 60, uniRadius: BosonRadii.md),
          ],
        ),
        SizedBox(height: 14),
        Bone.text(width: 110),
      ],
    );
  }
}
