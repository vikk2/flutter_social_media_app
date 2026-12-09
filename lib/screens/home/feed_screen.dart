import 'dart:math' as math;

import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';
import 'package:kaifinn_mobile/config/feed_refresh.dart';
import 'package:kaifinn_mobile/config/notification_store.dart';
import 'package:kaifinn_mobile/config/feed_tag.dart';
import 'package:kaifinn_mobile/screens/notifications/notifications_screen.dart';
import 'package:kaifinn_mobile/screens/posts/create_post_screen.dart';
import 'package:kaifinn_mobile/screens/search/search_screen.dart';
import 'package:kaifinn_mobile/services/notification_service.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/services/posts_service.dart';
import 'package:kaifinn_mobile/widgets/post/post_card.dart';
import 'package:kaifinn_mobile/widgets/post/story_rail.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';
import 'package:hugeicons/hugeicons.dart';

const Color _kBrandBlue = Color(0xFF00003C);

class _FeedTab {
  final String key;
  final String label;

  const _FeedTab(this.key, this.label);
}

// Same tabs as the web feed. "For you" and "Following" are live; the other two
// wait on the backend growing /posts/groups and /posts/trending.
const String _forYou = 'for-you';
const String _following = 'following';
const List<_FeedTab> _feedTabs = [
  _FeedTab(_forYou, 'For you'),
  _FeedTab(_following, 'Following'),
  _FeedTab('groups', 'Groups'),
  _FeedTab('hot', 'Hot topics'),
];

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final ScrollController _scroll = ScrollController();

  List<Post> posts = [];
  bool isLoading = true;
  String error = '';
  String activeTab = _forYou;

  /// Where the next page of the main feed starts, or null once the end has
  /// been reached. Opaque — whatever the API last handed back.
  String? cursor;

  /// True while a page after the first is in flight. Kept apart from
  /// [isLoading] so appending never blanks the posts already on screen.
  bool isLoadingMore = false;

  /// The Following tab keeps its own list: it is a different set of posts, and
  /// switching tabs shouldn't throw away what the other one already loaded.
  /// Fetched the first time the tab is opened — see [_onFollowChanged] for what
  /// makes it stale.
  List<Post> followingPosts = [];
  bool followingLoaded = false;
  bool followingLoading = false;
  String followingError = '';
  String? followingCursor;
  bool followingLoadingMore = false;

  bool get _isFollowingTab => activeTab == _following;

  @override
  void initState() {
    super.initState();
    FeedTagStore.tag.addListener(_onTagChanged);
    FeedRefresh.tick.addListener(_onRefreshRequested);
    _scroll.addListener(_onScroll);
    _loadUnread();
    _loadFeed();
    HomeScreen.tab.addListener(_onTabChanged);
    FollowStore.version.addListener(_onFollowChanged);
  }

  /// Just the count, for the bell. The list itself is only fetched when the
  /// screen behind the bell is opened.
  Future<void> _loadUnread() async {
    try {
      final page = await NotificationService().getNotifications();
      NotificationStore.set(page.unreadCount);
    } catch (_) {
      // a badge that cannot be fetched is not worth telling anyone about
    }
  }

  void _onTagChanged() {
    if (mounted) setState(() {});
  }

  /// The nav bar asking for a reload. Also takes you back to the top: pressing
  /// Home while halfway down a feed and having it silently refetch underneath
  /// you is worse than not refetching at all.
  void _onRefreshRequested() {
    if (!mounted) return;

    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }

    _isFollowingTab ? _loadFollowing() : _loadFeed();
    _loadUnread();
  }

  @override
  void dispose() {
    FeedTagStore.tag.removeListener(_onTagChanged);
    FeedRefresh.tick.removeListener(_onRefreshRequested);
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    HomeScreen.tab.removeListener(_onTabChanged);
    FollowStore.version.removeListener(_onFollowChanged);
    super.dispose();
  }

  void _onTabChanged() {
    if (mounted && HomeScreen.tab.value == HomeScreen.homeTab) {
      _reloadActive();
    }
  }

  /// Following someone changes what belongs in that tab, so the list we have is
  /// no longer the answer. Following happens all over the app — a post card, a
  /// profile — which is why this listens to the store rather than any one
  /// button.
  void _onFollowChanged() {
    if (!mounted) return;
    followingLoaded = false;
    if (_isFollowingTab) _loadFollowing();
  }

  void _reloadActive() {
    if (_isFollowingTab) {
      _loadFollowing();
    } else {
      _loadFeed();
    }
  }

  Future<void> _loadFeed() async {
    setState(() {
      isLoading = true;
      error = '';
    });
    try {
      final page = await PostsService().getFeed();
      if (!mounted) return;
      setState(() {
        posts = page.posts;
        cursor = page.nextCursor;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        error = 'Failed to load feed';
        isLoading = false;
      });
    }
  }

  Future<void> _loadFollowing() async {
    setState(() {
      followingLoading = true;
      followingError = '';
    });
    try {
      final page = await PostsService().getFollowingFeed();
      if (!mounted) return;
      setState(() {
        followingPosts = page.posts;
        followingCursor = page.nextCursor;
        followingLoaded = true;
        followingLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        followingError = 'Failed to load your following feed';
        followingLoading = false;
      });
    }
  }

  /// How close to the bottom the next page is asked for. Roughly two cards, so
  /// it lands before the reader gets there rather than after.
  static const double _loadMoreThreshold = 600;

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels < position.maxScrollExtent - _loadMoreThreshold) return;
    _loadMore();
  }

  /// The next page of whichever tab is showing.
  ///
  /// Silent about failure: a page that does not arrive leaves the feed exactly
  /// as it was, and the cursor with it, so the next scroll simply asks again.
  /// An error banner over a screen full of posts would be the loudest thing on
  /// it for the smallest problem.
  Future<void> _loadMore() async {
    if (_isFollowingTab) {
      if (followingLoadingMore || followingCursor == null) return;

      setState(() => followingLoadingMore = true);
      try {
        final page = await PostsService().getFollowingFeed(
          before: followingCursor,
        );
        if (!mounted) return;
        setState(() {
          followingPosts.addAll(page.posts);
          followingCursor = page.nextCursor;
        });
      } catch (_) {
      } finally {
        if (mounted) setState(() => followingLoadingMore = false);
      }
      return;
    }

    if (isLoadingMore || cursor == null) return;

    setState(() => isLoadingMore = true);
    try {
      final page = await PostsService().getFeed(before: cursor);
      if (!mounted) return;
      setState(() {
        posts.addAll(page.posts);
        cursor = page.nextCursor;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => isLoadingMore = false);
    }
  }

  // Grows with the OS text-size setting: at large accessibility scales the
  // label alone is taller than the fixed height the tabs used to get.
  // A point under the profile's 13.5: four keys across one track needs it, and
  // "Hot topics" would otherwise ellipsise on a narrow phone.
  static const double _tabLabelSize = 12.5;

  /// Everything in the bar that isn't the keys themselves: the groove's
  /// padding on both sides, plus the gap between the bar and the feed below.
  static const double _tabBarChrome = 5.0 * 2 + 6.0;

  double get _tabBarHeight {
    const pillPadding = 9.0 * 2; // breathing room above and below a label
    return math.max(
      52.0,
      MediaQuery.textScalerOf(context).scale(_tabLabelSize) * 1.5 +
          pillPadding +
          _tabBarChrome,
    );
  }

  /// A neumorphic segmented control, the same shape and values the profile
  /// screen uses: the track is a groove carved into the surface, and the
  /// selected tab is the one key standing proud of it.
  ///
  /// Equal shares of the track, exactly as the profile's — the horizontal
  /// scroll this used to have made the bar behave like nothing else in the app,
  /// and left the keys pressed against the groove's walls. Four labels rather
  /// than three is what the tighter type and padding below pay for.
  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: NeuInset(
        radius: 26,
        depth: 5,
        padding: const EdgeInsets.all(5),
        // The bar is [_tabBarHeight] tall in total, and the groove's own
        // padding plus the gap below it come out of that budget — the floating
        // header takes its extent from whatever this measures.
        child: SizedBox(
          height: _tabBarHeight - _tabBarChrome,
          child: Row(
            children: [
              for (final tab in _feedTabs)
                // No gap between them: the track's own padding is the only
                // inset, so the selected key sits in it like a thumb.
                Expanded(
                  child: _FeedTabPill(
                    label: tab.label,
                    selected: tab.key == activeTab,
                    fontSize: _tabLabelSize,
                    onTap: () {
                      setState(() => activeTab = tab.key);
                      if (tab.key == _following && !followingLoaded) {
                        _loadFollowing();
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _comingSoon() {
    final label = _feedTabs.firstWhere((t) => t.key == activeTab).label;

    // The one place the app uses neumorphism: the card is extruded from the
    // screen's tinted kNeuSurface background, which is what lets the soft
    // highlight read at all.
    return Align(
      // Nudged above the middle of this region: the app bar and tab bar above
      // it push a dead-centred card below the visual centre of the screen.
      alignment: const Alignment(0, -0.2),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: neuCard(radius: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kNeuSurface,
                shape: BoxShape.circle,
                boxShadow: neuExtruded(distance: 3, blur: 6),
              ),
              child: Icon(Icons.schedule, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 12),
            Text(
              'Coming soon',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "$label isn't wired up yet. This is just the lite version of KaiFinn.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Everything below the pinned tab bar. The short states fill what is left of
  // the viewport so their message stays centred instead of hugging the tabs.
  List<Widget> _contentSlivers() {
    Widget fill(Widget child) =>
        SliverFillRemaining(hasScrollBody: false, child: child);

    if (activeTab != _forYou && !_isFollowingTab) return [fill(_comingSoon())];

    final loading = _isFollowingTab ? followingLoading : isLoading;
    final message = _isFollowingTab ? followingError : error;
    final tag = FeedTagStore.tag.value;
    final all = _isFollowingTab ? followingPosts : posts;
    // filtered here rather than at fetch: the tag is a view of what is already
    // loaded, and clearing it should not cost a round trip
    final list = tag == null
        ? all
        : all.where((p) => FeedTagStore.matches(p.content, tag)).toList();

    if (loading) {
      return [fill(const Center(child: CircularProgressIndicator()))];
    }
    if (message.isNotEmpty) {
      return [
        fill(
          Center(
            child: Text(
              message,
              style: GoogleFonts.poppins(color: Colors.blueGrey),
            ),
          ),
        ),
      ];
    }
    if (list.isEmpty) {
      return [
        fill(
          Center(
            child: Text(
              // the Following tab is empty for a different reason, and the fix
              // is different too: follow someone
              tag != null
                  ? 'Nothing tagged #$tag yet'
                  : _isFollowingTab
                  ? 'Follow a few people and their posts will land here'
                  : 'No posts yet',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.blueGrey),
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: EdgeInsets.only(bottom: bottomContentGap(context)),
        // Separated rather than a plain builder: with the cards gone the only
        // thing marking where one post ends is this hairline, and making it the
        // list's separator means it lands strictly *between* posts — a border
        // on the card itself would also draw one under the last post, against
        // nothing.
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (context, index) =>
              Divider(height: 1, thickness: 1, color: Colors.grey.shade200),
          itemBuilder: (context, index) {
            final post = list[index];
            return PostCard(
              key: ValueKey(post.id),
              post: post,
              clamp: true,
              // one continuous column, the way the rail and the tab bar above
              // it already read — see PostCard.threaded
              threaded: true,
              // a deleted post is gone from every list it was in
              onDeleted: () => setState(() {
                posts.remove(post);
                followingPosts.remove(post);
              }),
            );
          },
        ),
      ),
      // Only while a page is on its way. At the end of the feed there is
      // nothing to say — a permanent "that's everything" is a line of text
      // most readers will never scroll far enough to want.
      if (_isFollowingTab ? followingLoadingMore : isLoadingMore)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: 24),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        ),
    ];
  }

  /// A filter the user can see and undo. Without this a tapped tag would look
  /// like the feed had simply lost most of its posts.
  Widget _tagChip(String tag) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: FeedTagStore.clear,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            decoration: BoxDecoration(
              color: const Color(0xFF00003C),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '#$tag',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.close, size: 15, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            const UserAvatar(radius: 22),
            const SizedBox(width: 10),
            Text(
              'KaiFinn Lite',
              style: GoogleFonts.merriweatherSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const SearchScreen()),
            ),
            tooltip: 'Search',
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedSearch01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
          ),
          const NotificationBell(),
          IconButton(
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedAddCircle,
              color: Colors.black87,
              strokeWidth: 1.8,
            ),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CreatePostScreen(),
                ),
              );
              if (result == true) {
                _loadFeed(); // refresh feed after successfully creating a post
              }
            },
          ),
        ],
      ),
      // One scroll view for the whole feed: the story rail scrolls away with
      // the posts, and the tab bar floats back in under the app bar whenever
      // the scroll turns around.
      body: RefreshIndicator(
        onRefresh: _loadFeed,
        child: CustomScrollView(
          controller: _scroll,
          // Keeps pull-to-refresh working on the short states (loading, error,
          // empty) where the content alone wouldn't be scrollable.
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: kScreenTopGap), // gap
                  const StoryRail(), // story component
                  const SizedBox(height: 6),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: Colors.grey.shade200,
                  ), //. divider
                  const SizedBox(height: 4),
                ],
              ),
            ),
            // Rides with the bottom nav: gone while you read down the feed,
            // back on the first flick up. Floating rather than pinned, so the
            // sliver's own geometry does the hiding — collapsing a pinned
            // header mid-scroll would shorten the list under the finger and
            // jump the posts.
            SliverFloatingHeader(
              // Opaque so the posts scroll underneath it, not through it — it
              // floats back in *over* the feed rather than pushing it down.
              child: ColoredBox(color: kNeuSurface, child: _tabBar()),
            ),
            // the active tag, and the way out of it
            if (FeedTagStore.tag.value != null)
              SliverToBoxAdapter(child: _tagChip(FeedTagStore.tag.value!)),
            ..._contentSlivers(),
          ],
        ),
      ),
    );
  }
}

/// One key in the feed's segmented control.
///
/// Sized to its own label rather than to a share of the row: "Hot topics" and
/// "Groups" are far apart in width, and equal shares would either clip the long
/// one or leave the short one swimming.
class _FeedTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final double fontSize;
  final VoidCallback onTap;

  const _FeedTabPill({
    required this.label,
    required this.selected,
    required this.fontSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      // Selected stands out of the groove; unselected paints nothing at all,
      // so it lies flat on the floor of it. A fill of any kind there would
      // read as a second, shallower key rather than an empty slot.
      decoration: selected
          ? neuCard(radius: 22, distance: 3, blur: 7)
          : const BoxDecoration(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        // Clips the ink splash to the pill rather than letting it square off
        // at the Material's bounds.
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // Vertically the same 9 the profile's pills use, so the two bars sit
          // at the same weight. Tighter across than its 18 though: four keys
          // share this track where the profile has three, and "Hot topics" is
          // the one that decides whether they all fit.
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
            child: Text(
              label,
              maxLines: 1,
              // The key is as wide as its share of the row now, not its label,
              // so the text has to place itself inside it.
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                // The key is kNeuSurface, not a blue fill, so the label
                // carries the brand colour itself.
                color: selected ? _kBrandBlue : kTextMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
