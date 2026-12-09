import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/screens/articles/articles_screen.dart';
import 'package:kaifinn_mobile/screens/courses/courses_screen.dart';
import 'package:kaifinn_mobile/screens/music/music_screen.dart';
import 'package:kaifinn_mobile/screens/quotes/quotes_screen.dart';
import 'package:kaifinn_mobile/config/feed_refresh.dart';
import 'package:kaifinn_mobile/widgets/common/app_bottom_nav.dart';
import 'package:kaifinn_mobile/widgets/music/mini_player.dart';
import 'feed_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  // Selected bottom-nav tab. Anything (e.g. an app-bar avatar) can switch tabs
  // by setting this, without pushing a new route that would hide the nav bar.
  static final ValueNotifier<int> tab = ValueNotifier(0);

  static const int homeTab = 0;
  // Articles reloads when you land on it: the list is written from the web, so
  // it goes stale while the tab sits alive in the IndexedStack.
  static const int articlesTab = 2;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // static const rather than an instance field: an instance field is built
  // once when the State is created, so hot reload would keep an out-of-date
  // list while the nav bar below already shows the new destinations.
  static const List<Widget> _screens = [
    FeedScreen(),
    CoursesScreen(),
    ArticlesScreen(),
    QuotesScreen(),
    MusicScreen(),
  ];

  final BottomNavVisibility _navVisibility = BottomNavVisibility();

  @override
  void initState() {
    super.initState();
    HomeScreen.tab.addListener(
      _onTabChanged,
    ); // ចាំ listen ទៅកាន់ ValueNotifier ដើម្បី update UI នៅពេល tab ផ្លាស់ប្តូរ
  }

  @override
  void dispose() {
    HomeScreen.tab.removeListener(_onTabChanged);
    _navVisibility.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    // a tab you just landed on should never open with the bar hidden, whatever
    // the scroll position it kept from last time
    _navVisibility.show();
    if (mounted) setState(() {});
  }

  /// Only the feed trades the bar for reading room. The other tabs are places
  /// you go to pick something rather than to read on, so the way out of them
  /// stays on screen.
  bool _onScroll(UserScrollNotification notification) {
    if (HomeScreen.tab.value != HomeScreen.homeTab) return false;
    return _navVisibility.handleScroll(notification);
  }

  @override
  Widget build(BuildContext context) {
    final currentTab = HomeScreen.tab.value;
    return Scaffold(
      extendBody: true,
      // Listening here rather than inside the feed: the notifier belongs to
      // this screen, which is the one that owns the bar. Which tab's scrolls
      // count is decided in [_onScroll].
      body: NotificationListener<UserScrollNotification>(
        onNotification: _onScroll,
        child: IndexedStack(index: currentTab, children: _screens),
      ),
      // The mini bar rides with the nav rather than sitting inside a screen:
      // playback survives leaving the music tab, and the bar has to survive
      // with it. It renders nothing when there is no track.
      //
      // Both slide away together — leaving the mini player behind would strand
      // it in mid-air, since the slot keeps its full height either way.
      bottomNavigationBar: HidingBottomNav(
        visibility: _navVisibility,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            AppBottomNav(
              currentIndex: currentTab,
              onDestinationSelected: (index) {
                // Home always reloads, whether you were already there or coming
                // back to it — the tab people press when they want to see what
                // is new.
                if (index == HomeScreen.homeTab) FeedRefresh.request();
                HomeScreen.tab.value = index;
              },
            ),
          ],
        ),
      ),
    );
  }
}
