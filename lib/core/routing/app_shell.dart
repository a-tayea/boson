import 'package:boson/core/widgets/boson_dot.dart';
import 'package:boson/features/cart/presentation/widgets/cart_count_badge.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The five tabs.
class AppShell extends StatelessWidget {
  /// Creates the shell around [navigationShell].
  const AppShell({required this.navigationShell, super.key});

  /// The branch the router is showing.
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _ParticleBar(
        index: navigationShell.currentIndex,
        count: 5,
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: navigationShell.goBranch,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: l10n.tabHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.search),
              label: l10n.tabSearch,
            ),
            NavigationDestination(
              icon: const CartCountBadge(
                icon: Icon(Icons.shopping_cart_outlined),
              ),
              selectedIcon: const CartCountBadge(
                icon: Icon(Icons.shopping_cart),
              ),
              label: l10n.tabCart,
            ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long),
              label: l10n.tabOrders,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline),
              selectedIcon: const Icon(Icons.person),
              label: l10n.tabProfile,
            ),
          ],
        ),
      ),
    );
  }
}

/// Hairline over the tabs, with the particle resting above the open one.
class _ParticleBar extends StatelessWidget {
  const _ParticleBar({
    required this.index,
    required this.count,
    required this.child,
  });

  final int index;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const size = 7.0;
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: child,
        ),
        PositionedDirectional(
          top: (1 - size) / 2,
          start: 0,
          end: 0,
          child: IgnorePointer(
            child: AnimatedAlign(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional(_alignmentOf(context, size), 0),
              child: const BosonDot(size: size),
            ),
          ),
        ),
      ],
    );
  }

  /// Alignment moves the free space, so the dot width is taken out of it.
  double _alignmentOf(BuildContext context, double size) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= size) {
      return 0;
    }
    final center = width * (index + 0.5) / count;
    return (center - size / 2) / (width - size) * 2 - 1;
  }
}
