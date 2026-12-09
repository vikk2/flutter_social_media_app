import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

/// Whether the bar is on screen, driven by which way the user is scrolling.
///
/// Screens own one of these and feed it their scroll notifications; the bar
/// itself only listens, so a screen with no scrollable simply never hides it.
class BottomNavVisibility extends ValueNotifier<bool> {
  BottomNavVisibility() : super(true);

  /// Hand this straight to a `NotificationListener<UserScrollNotification>`
  /// above the screen's scrollable. Always returns false — the notification is
  /// being observed, not consumed.
  bool handleScroll(UserScrollNotification notification) {
    // Horizontal scrollables (a course rail, the TabBarView carrying the tabs)
    // bubble through here too, and swiping sideways is not a reason to move
    // the bar.
    if (notification.metrics.axis != Axis.vertical) return false;

    switch (notification.direction) {
      // content travelling up the screen = reading onward, get out of the way
      case ScrollDirection.reverse:
        value = false;
      case ScrollDirection.forward:
        value = true;
      // a scroll ending says nothing about intent, so the bar stays as it is
      case ScrollDirection.idle:
        break;
    }
    return false;
  }

  /// Brings the bar back for reasons that aren't scrolling — switching tabs,
  /// say, where the destination is what the user is now looking for.
  void show() => value = true;
}

/// Slides [child] off the bottom of the screen while [visibility] is false.
///
/// It keeps its layout space throughout: the slot's height feeds the bottom
/// padding screens leave for the bar, and shrinking it would re-lay-out the
/// list under the finger mid-scroll.
class HidingBottomNav extends StatelessWidget {
  final BottomNavVisibility visibility;
  final Widget child;

  const HidingBottomNav({
    required this.visibility,
    required this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: visibility,
      // the bar is passed through rather than rebuilt: only the offset changes
      child: child,
      builder: (context, visible, nav) => AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        // an off-screen bar must not keep answering taps in the space it left
        child: IgnorePointer(ignoring: !visible, child: nav),
      ),
    );
  }
}

/// The app's bottom navigation bar.
///
/// Lives here rather than inside HomeScreen because screens pushed *over*
/// HomeScreen (the profile) show the same bar, so the user is never stranded
/// on a screen with no way back into the tabs.
class AppBottomNav extends StatelessWidget {
  /// The tab a destination tap should be reported against, and the one drawn
  /// as selected when [showSelection] is true.
  final int currentIndex;

  final ValueChanged<int> onDestinationSelected;

  /// False on screens that aren't one of the destinations: the bar still
  /// navigates, but nothing is highlighted, since none of the tabs is what
  /// you're looking at.
  final bool showSelection;

  const AppBottomNav({
    required this.currentIndex,
    required this.onDestinationSelected,
    this.showSelection = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kNeuSurface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: NavigationBar(
          // NavigationBar asserts this is a real destination, so it always
          // points at a tab; showSelection decides whether that shows.
          selectedIndex: currentIndex,
          onDestinationSelected: onDestinationSelected,
          backgroundColor: kNeuSurface,
          indicatorColor: showSelection
              ? const Color(0xFF00003C)
              : Colors.transparent,
          height: 64,
          destinations: [
            NavigationDestination(
              icon: _NavIcon(HugeIcons.strokeRoundedHome01),
              selectedIcon: _NavIcon(
                HugeIcons.strokeRoundedHome01,
                selected: showSelection,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: _NavIcon(HugeIcons.strokeRoundedBookOpen01),
              selectedIcon: _NavIcon(
                HugeIcons.strokeRoundedBookOpen01,
                selected: showSelection,
              ),
              label: 'Course',
            ),
            NavigationDestination(
              icon: _NavIcon(HugeIcons.strokeRoundedNews),
              selectedIcon: _NavIcon(
                HugeIcons.strokeRoundedNews,
                selected: showSelection,
              ),
              label: 'Articles',
            ),
            NavigationDestination(
              icon: _NavIcon(HugeIcons.strokeRoundedQuoteDown),
              selectedIcon: _NavIcon(
                HugeIcons.strokeRoundedQuoteDown,
                selected: showSelection,
              ),
              label: 'Quotes',
            ),
            NavigationDestination(
              icon: _NavIcon.svg('assets/icons/music_icon.svg'),
              selectedIcon: _NavIcon.svg(
                'assets/icons/music_icon.svg',
                selected: showSelection,
              ),
              label: 'Music',
            ),
            // No Profile destination: the app-bar avatar opens it instead.
          ],
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  final List<List<dynamic>>? hugeIcon;
  final String? svgAsset;
  final bool selected;

  const _NavIcon(this.hugeIcon, {this.selected = false}) : svgAsset = null;

  /// For destinations whose artwork ships as an SVG rather than a HugeIcon.
  const _NavIcon.svg(this.svgAsset, {this.selected = false}) : hugeIcon = null;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : Colors.grey.shade600;

    final asset = svgAsset;
    if (asset != null) {
      return SvgPicture.asset(
        asset,
        width: 24,
        height: 24,
        // the file strokes with currentColor, so tint it to match the others
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    }

    return HugeIcon(
      icon: hugeIcon!,
      size: 24,
      color: color,
      strokeWidth: selected ? 2.2 : 1.8,
    );
  }
}
