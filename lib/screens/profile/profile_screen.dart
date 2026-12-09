import 'dart:math' as math;

import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/course.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/services/course_services.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/services/share_service.dart';
import 'package:kaifinn_mobile/services/posts_service.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/course/course_card.dart';
import 'package:kaifinn_mobile/widgets/user/follow_list_sheet.dart';
import 'package:kaifinn_mobile/widgets/common/neu_tabs.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';
import 'package:kaifinn_mobile/widgets/post/post_card.dart';

import 'package:kaifinn_mobile/widgets/post/share_actions.dart';
import 'package:kaifinn_mobile/widgets/common/app_bottom_nav.dart';
import 'package:kaifinn_mobile/screens/profile/edit_profile_screen.dart';
import 'package:kaifinn_mobile/screens/profile/settings_screen.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

class ProfileScreen extends StatefulWidget {
  final int? userId;

  const ProfileScreen({this.userId, super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

const Color _kBrandBlue = Color(0xFF00003C);

class _ProfileScreenState extends State<ProfileScreen> {
  User? user;

  /// Posts by this profile. Null until loaded, which is what the tab shows a
  /// spinner for rather than an empty state.
  List<Post>? userPosts;

  /// Where the next page of them starts, or null once the end has been
  /// reached. Opaque — whatever the API last handed back.
  String? _postsCursor;

  /// True while a page after the first is in flight, so the tab can show a
  /// spinner under the list without blanking what is already on it.
  bool _postsLoadingMore = false;
  bool isLoading = true;
  String error = '';
  int activeTab = 0;

  /// True on your own profile — either it was opened without a [userId], or the
  /// one it was opened with turned out to be you (tapping your own post).
  bool isSelf = true;

  /// Null until the stats land — the counts show a dash rather than a wrong
  /// zero, and the follow button waits for the state it should be in.
  FollowStats? followStats;

  /// Blocks a second tap while the toggle is in flight.
  bool isFollowLoading = false;

  /// Whether the header's follow pill has scrolled under the app bar, which is
  /// what puts the bar's own follow button on screen. The two are the same
  /// action, so only ever one of them is visible.
  bool _showAppBarFollow = false;

  /// The header pill, so its position on screen can be asked for directly. The
  /// header's height varies with the bio and full name, so a fixed scroll
  /// offset would be a guess that's wrong on most profiles.
  final GlobalKey _followPillKey = GlobalKey();

  final ScrollController _scrollController = ScrollController();

  // Only posts have an endpoint behind them today; "Courses" waits on the
  // backend growing something like /users/<id>/courses.
  List<String> get _profileTabs => [
    isSelf ? 'Your posts' : 'Posts',
    'Shares',
    'Courses',
  ];

  /// Posts this profile has shared, with who shared them. Null until loaded,
  /// which is what the tab shows a spinner for rather than an empty state.
  List<SharedPost>? sharedPosts;

  /// Courses this profile saved for later. Null until loaded, which is what
  /// the tab shows a spinner for rather than an empty state.
  List<CourseSummary>? savedCourses;

  /// Courses this profile is enrolled in — bought, as opposed to bookmarked.
  List<CourseSummary>? enrolledCourses;

  @override
  void initState() {
    super.initState();
    // Pushed fresh from the app-bar avatar each time, so a load here is enough
    // to catch posts created or deleted from another tab.
    _loadProfile();
    FollowStore.version.addListener(_onFollowChanged);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    FollowStore.version.removeListener(_onFollowChanged);
    _scrollController.dispose();
    super.dispose();
  }

  /// Hand the follow action to the app bar once the header's pill has passed
  /// under it, and hand it back when the pill comes into view again.
  void _onScroll() {
    final pill = _followPillKey.currentContext;
    var show = false;

    if (pill != null) {
      final box = pill.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        // Where the bottom of the pill sits, against where the app bar ends:
        // the pill is gone once its last pixel is behind the bar.
        final bottom = box.localToGlobal(Offset.zero).dy + box.size.height;
        final barBottom = MediaQuery.paddingOf(context).top + kToolbarHeight;
        show = bottom <= barBottom;
      }
    }

    if (show != _showAppBarFollow) setState(() => _showAppBarFollow = show);

    // The same scroll answers two questions: where the follow pill is, and
    // whether the posts are nearly exhausted.
    //
    // Guarded because this is also called from a post-frame callback once the
    // follow stats land, and at that point the scroll view may not exist —
    // a profile still loading, or one that failed, has no list attached.
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - _loadMoreThreshold) {
      _loadMorePosts();
    }
  }

  /// How close to the bottom the next page is asked for. Roughly two cards, so
  /// it lands before the reader gets there rather than after.
  static const double _loadMoreThreshold = 600;

  /// The next page of this profile's posts.
  ///
  /// Only while the Posts tab is the one showing: the other two tabs load in
  /// full, and reaching the bottom of a course rail says nothing about wanting
  /// more posts.
  ///
  /// Silent about failure, like the feed's: the list and its cursor are left as
  /// they were, so the next scroll simply asks again.
  Future<void> _loadMorePosts() async {
    final id = user?.id;
    if (id == null || activeTab != 0) return;
    if (_postsLoadingMore || _postsCursor == null) return;

    setState(() => _postsLoadingMore = true);
    try {
      final page = await PostsService().getUserPosts(id, before: _postsCursor);
      if (!mounted) return;
      setState(() {
        userPosts?.addAll(page.posts);
        _postsCursor = page.nextCursor;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _postsLoadingMore = false);
    }
  }

  /// This profile was followed from a post card while we were open. Move the
  /// button and the tally to match.
  void _onFollowChanged() {
    final stats = followStats;
    final id = user?.id;
    if (!mounted || stats == null || id == null) return;

    final stored = FollowStore.get(id);
    if (stored == null || stored == stats.isFollowing) return;
    setState(() => followStats = stats.withFollowing(stored));
  }

  Future<void> _loadProfile() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final result = widget.userId == null
          ? await UserService().getProfile()
          : await UserService().getPublicProfile(widget.userId!);
      // Cached, so this costs nothing on the common path.
      final me = await UserAvatar.currentUser();
      if (!mounted) return;
      setState(() {
        user = result;
        isSelf = result.id == me.id;
        isLoading = false;
      });
      _loadFollowStats(result.id);
      _loadUserPosts(result.id);
      _loadShares(result.id);
      _loadSavedCourses(result.id);
      _loadEnrolledCourses(result.id);
    } catch (e) {
      setState(() {
        error = 'Failed to load profile';
        isLoading = false;
      });
    }
  }

  /// Fetched after the profile rather than with it: the page is readable
  /// without the counts, so a slow or failing stats call shouldn't hold up
  /// everything else or turn the whole screen into an error.
  Future<void> _loadFollowStats(int userId) async {
    try {
      final stats = await FollowService().getStats(userId);
      if (!mounted) return;
      setState(() => followStats = stats);
      // The pill only exists once the stats land. If they land after you've
      // already scrolled past where it sits, no scroll event is coming to work
      // that out — so ask once, as soon as it has been laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScroll();
      });
      // Freshly fetched, so it outranks whatever the feed payload told the
      // cards about this author.
      FollowStore.set(userId, stats.isFollowing);
    } catch (_) {}
  }

  /// Fetched after the profile, like the other tabs: the header is readable
  /// without the posts, so a slow call here shouldn't hold it up.
  Future<void> _loadUserPosts(int userId) async {
    try {
      final page = await PostsService().getUserPosts(userId);
      if (!mounted) return;
      setState(() {
        userPosts = page.posts;
        _postsCursor = page.nextCursor;
      });
    } catch (_) {
      // An empty list rather than a stuck spinner — the tab is not worth an
      // error state of its own.
      if (mounted) setState(() => userPosts = []);
    }
  }

  /// Loaded alongside the stats rather than with the profile: the page is
  /// readable without this tab, so a slow shares call shouldn't hold up the
  /// header or turn the whole screen into an error.
  Future<void> _loadShares(int userId) async {
    try {
      final shares = await ShareService.getProfileShares(userId);
      if (!mounted) return;
      setState(() => sharedPosts = shares);

      // Freshly fetched, so it outranks whatever the feed told the cards.
      // Only your own shares say anything about what *you* have shared.
      if (isSelf) {
        for (final shared in shares) {
          ShareStore.set(shared.post.id, true);
        }
      }
    } catch (_) {
      // An empty list rather than a stuck spinner — the tab is not worth an
      // error state of its own.
      if (mounted) setState(() => sharedPosts = []);
    }
  }

  /// Loaded alongside the shares, for the same reason: the header shouldn't
  /// wait on a tab you may never open.
  Future<void> _loadSavedCourses(int userId) async {
    try {
      final courses = await CoursesService().getSavedCourses(userId);
      if (!mounted) return;
      setState(() => savedCourses = courses);

      for (final course in courses) {
        SavedCourseStore.set(course.id, true);
      }
    } catch (_) {
      if (mounted) setState(() => savedCourses = []);
    }
  }

  Future<void> _loadEnrolledCourses(int userId) async {
    try {
      final courses = await CoursesService().getEnrolledCourses(userId);
      if (!mounted) return;
      setState(() => enrolledCourses = courses);
    } catch (_) {
      if (mounted) setState(() => enrolledCourses = []);
    }
  }

  /// Optimistic, like the post card's heart: flip now, roll back if the request
  /// fails. The count moves with the button so the two never disagree on screen.
  Future<void> _toggleFollow() async {
    final stats = followStats;
    if (stats == null || user == null || isFollowLoading) return;

    setState(() {
      followStats = stats.withFollowing(!stats.isFollowing);
      isFollowLoading = true;
    });
    // Publish straight away so this author's cards in the feed flip with it.
    FollowStore.set(user!.id, !stats.isFollowing);

    try {
      final following = await FollowService().toggleFollow(user!.id);
      if (!mounted) return;
      // The server is the authority on where we landed — a double tap or a
      // stale view can put us somewhere the optimistic guess didn't expect.
      setState(() => followStats = stats.withFollowing(following));
      FollowStore.set(user!.id, following);
    } catch (e) {
      if (!mounted) return;
      setState(() => followStats = stats);
      FollowStore.set(user!.id, stats.isFollowing);
      showNeuSnack(
        context,
        'Failed to update follow',
        tone: NeuSnackTone.error,
      );
    } finally {
      if (mounted) setState(() => isFollowLoading = false);
    }
  }

  /// What the follow action offers right now. "Follow back" only while they
  /// follow you and you don't follow them — once you do, there is nothing left
  /// to follow back.
  String get _followLabel {
    final stats = followStats;
    if (stats == null || stats.isFollowing) return 'Following';
    return stats.followsYou ? 'Follow back' : 'Follow';
  }

  Future<void> _openEditProfile() async {
    if (user == null) return;
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => EditProfileScreen(user: user!)),
    );
    if (updated == true) {
      UserAvatar.invalidate();
      _loadProfile(); // refresh after a successful edit
    }
  }

  /// Logging out lives in here now, along with the way to the profile editor.
  /// Comes back true when something in there changed the profile behind it.
  Future<void> _openSettings() async {
    if (user == null) return;
    final changed = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => SettingsScreen(user: user!)),
    );
    if (changed == true && mounted) _loadProfile();
  }

  /// One of the two tallies. A null [count] means the stats haven't landed —
  /// an em dash rather than a zero, which would be a claim we can't make yet.
  ///
  /// Tapping opens the list behind the number. Not tappable until the count is
  /// in: a sheet opened over a profile we haven't finished loading has nothing
  /// to show.
  Widget _followCount(int? count, String label, FollowListKind kind) {
    final plural = (count ?? 0) == 1 ? label : '${label}s';
    final text = Text(
      '${count ?? '—'} $plural',
      style: GoogleFonts.poppins(
        fontSize: 14,
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
    );

    if (count == null) return text;

    return GestureDetector(
      onTap: () => _openFollowList(kind),
      // The number is a small target on its own, so the padding around it is
      // part of what you're tapping.
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: text,
      ),
    );
  }

  Future<void> _openFollowList(FollowListKind kind) async {
    await FollowListSheet.show(
      context,
      userId: user!.id,
      kind: kind,
      isSelf: isSelf,
    );
    if (!mounted) return;
    _loadFollowStats(user!.id);
  }

  String _formatJoined(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: AppBottomNav(
        currentIndex: HomeScreen.tab.value,
        showSelection: false,
        onDestinationSelected: (index) {
          HomeScreen.tab.value = index;
          Navigator.pop(context);
        },
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF00003C)),
            )
          : error.isNotEmpty
          ? Center(
              child: Text(
                error,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
              ),
            )
          // One scroll view for the whole page rather than a scrollable tab
          // penned under a fixed header: the header used to hold its ground
          // and leave the grid a letterbox to move in. The blue block scrolls
          // away with the posts now, and the tab bar pins under it so you can
          // still switch tabs from the bottom of a long list.
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                // Back and logout stay put while everything else scrolls: the
                // way off the screen shouldn't be something you have to scroll
                // back up to find. Same blue as the header below it, so at rest
                // the two read as one block and the bar only becomes visible
                // once the profile slides under it.
                SliverAppBar(
                  pinned: true,
                  // Dragged past the top, the whole view slides down and would
                  // otherwise leave the scaffold's grey showing behind the
                  // status bar. Stretching hands the overscroll to the bar's
                  // own background instead, so the blue simply grows.
                  stretch: true,
                  flexibleSpace: const ColoredBox(color: _kBrandBlue),
                  backgroundColor: _kBrandBlue,
                  elevation: 0,
                  // no tint or shadow when content passes beneath: the bar is
                  // meant to keep the header's flat blue, not lift off it
                  scrolledUnderElevation: 0,
                  leading: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedArrowLeft01,
                      strokeWidth: 1.8,
                    ),
                    color: Colors.white,
                    tooltip: 'Back',
                  ),
                  // Editing lives down in the stats row, so your own profile
                  // only needs logout up here. Someone else's gets the follow
                  // action instead — pinned, so it stays reachable once the
                  // header has scrolled away.
                  actions: [
                    if (isSelf)
                      IconButton(
                        onPressed: _openSettings,
                        icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedSettings02,
                          strokeWidth: 1.8,
                        ),
                        color: Colors.white,
                        tooltip: 'Settings',
                      )
                    // Nothing until the stats land: "Follow" and "Following"
                    // are different claims, and guessing means correcting it a
                    // moment later in front of the user.
                    else if (followStats != null)
                      // A stand-in for the header's pill, shown only while that
                      // pill is out of sight — never both at once, and never a
                      // gap where the action isn't offered at all. Fading
                      // rather than appearing, so the handover reads as the one
                      // button moving up rather than a second one arriving.
                      IgnorePointer(
                        ignoring: !_showAppBarFollow,
                        child: AnimatedOpacity(
                          opacity: _showAppBarFollow ? 1 : 0,
                          duration: const Duration(milliseconds: 150),
                          child: Padding(
                            // The same 20 the header's content is held off the
                            // screen edge by, so the button lines up with the
                            // block below it.
                            padding: const EdgeInsets.only(right: 20),
                            child: Center(
                              child: _HeaderPillButton(
                                label: _followLabel,
                                // The settled state sits back; the invitation
                                // to act stands proud.
                                subdued: followStats!.isFollowing,
                                dense: true,
                                onTap: _toggleFollow,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SliverToBoxAdapter(child: _buildHeader()),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _ProfileTabBar(
                    height: _tabBarExtent,
                    // Opaque, or the grid scrolls through the bar instead of
                    // under it.
                    child: ColoredBox(
                      color: kNeuSurface,
                      // The gaps that used to be SizedBoxes either side of the
                      // bar, folded into the slot the header reserves.
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: _tabBar(),
                      ),
                    ),
                  ),
                ),
                switch (activeTab) {
                  0 => _postsTab(),
                  1 => _sharesTab(),
                  _ => _coursesTab(),
                },
              ],
            ),
    );
  }

  /// Height of the pinned slot: the groove itself, plus the 16 above and below
  /// it. The numbers mirror [NeuTabBar]'s own padding and label — a persistent
  /// header has to state its extent up front, so it cannot ask the bar.
  double get _tabBarExtent {
    const groovePadding = 5.0 * 2; // NeuInset's padding, top and bottom
    const pillPadding = 9.0 * 2; // breathing room above and below a label
    const gaps = 16.0 * 2;
    final label = MediaQuery.textScalerOf(context).scale(13.5) * 1.5;
    return math.max(48.0, label + pillPadding + groovePadding) + gaps;
  }

  /// Underlined tabs, the same shape the feed uses.
  /// A neumorphic segmented control: the track is a groove carved into the
  /// screen, and the selected tab is the one key standing proud of it.
  ///
  /// This is the treatment's natural home — the scaffold is already
  /// [kNeuSurface], which is what the highlight needs to read against.
  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: NeuTabBar(
        labels: _profileTabs,
        selectedIndex: activeTab,
        onSelected: (index) => setState(() => activeTab = index),
      ),
    );
  }

  Widget _coursesTab() {
    final enrolled = enrolledCourses;
    final saved = savedCourses;

    if (enrolled == null || saved == null) {
      return _fill(
        const Center(child: CircularProgressIndicator(color: _kBrandBlue)),
      );
    }

    if (enrolled.isEmpty && saved.isEmpty) {
      return _fill(
        _emptyState(
          isSelf ? 'No courses yet' : 'No courses to show',
          asset: 'search_course.png',
        ),
      );
    }

    // Each section scrolls sideways, so a long list stays one row deep and both
    // are reachable without scrolling past one of them.
    return SliverPadding(
      padding: EdgeInsets.only(bottom: bottomContentGap(context)),
      sliver: SliverList.list(
        children: [
          if (enrolled.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _courseSectionTitle(
                isSelf ? 'My courses' : 'Enrolled',
                enrolled.length,
              ),
            ),
            const SizedBox(height: 12),
            _courseRail(enrolled, owned: true),
          ],
          if (saved.isNotEmpty) ...[
            if (enrolled.isNotEmpty) const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _courseSectionTitle('Saved for later', saved.length),
            ),
            const SizedBox(height: 12),
            _courseRail(saved),
          ],
        ],
      ),
    );
  }

  /// A tab with nothing to scroll — a spinner or an empty state — given the
  /// room left under the header, which is the same space it had back when the
  /// tab lived in an Expanded.
  Widget _fill(Widget child) =>
      SliverFillRemaining(hasScrollBody: false, child: child);

  /// One sideways row of course cards. The rail runs edge to edge — its own
  /// padding is what holds the first and last card off the screen edge, so the
  /// row scrolls out of the margin rather than stopping at it.
  Widget _courseRail(List<CourseSummary> courses, {bool owned = false}) {
    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: courses.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) => SizedBox(
          width: 290,
          child: CourseCard(course: courses[index], owned: owned),
        ),
      ),
    );
  }

  Widget _courseSectionTitle(String label, int count) {
    return Row(
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$count',
          style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
        ),
      ],
    );
  }

  /// The empty state shared by the tabs that are just "nothing here".
  ///
  /// Each caller brings its own artwork: an illustration that reads as the
  /// thing you haven't done yet is worth more than one generic picture, and a
  /// courses drawing under "No posts yet" reads as the wrong prompt.
  Widget _emptyState(String message, {required String asset}) {
    return Align(
      // Above the middle of this region: the bottom nav floats over it (the
      // scaffold sets extendBody), so a dead-centred illustration sits low.
      alignment: const Alignment(0, -0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/$asset',
            width: 200,
            // These sources run to several thousand pixels wide — decoding one
            // whole to paint 200 costs well over a hundred megabytes of bitmap.
            cacheWidth: 600,
          ),
          Text(
            message,
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _postsTab() {
    final posts = userPosts;
    if (posts == null) {
      return _fill(
        const Center(child: CircularProgressIndicator(color: _kBrandBlue)),
      );
    }
    if (posts.isEmpty) {
      return _fill(_emptyState('No posts yet', asset: 'image3d.png'));
    }

    // Full cards, the same ones the feed builds, rather than a wall of
    // thumbnails: a post here reads as the post it is — text, actions and all
    // — instead of a crop you have to open to understand. No side padding, for
    // the same reason the feed has none: the card is the full width of the
    // screen.
    return SliverPadding(
      padding: EdgeInsets.only(bottom: bottomContentGap(context)),
      sliver: SliverList.builder(
        // one past the end while a page is on its way, for the spinner
        itemCount: posts.length + (_postsLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == posts.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _kBrandBlue,
                  ),
                ),
              ),
            );
          }

          final post = posts[index];
          return PostCard(
            key: ValueKey(post.id),
            post: post,
            // long posts stay a few lines here, as in the feed: this is a
            // list to scan, and the detail screen is where one is read whole
            clamp: true,
            onDeleted: () => setState(() => userPosts?.remove(post)),
          );
        },
      ),
    );
  }

  // post tab
  Widget _sharesTab() {
    final shares = sharedPosts;
    if (shares == null) {
      return _fill(
        const Center(child: CircularProgressIndicator(color: _kBrandBlue)),
      );
    }
    if (shares.isEmpty) {
      return _fill(_sharesEmptyState());
    }

    return SliverPadding(
      padding: EdgeInsets.only(bottom: bottomContentGap(context)),
      sliver: SliverList.builder(
        itemCount: shares.length,
        itemBuilder: (context, index) {
          final shared = shares[index];
          return Column(
            key: ValueKey(shared.sharedBy.shareId),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Who put this here, above the post it points at — the share has
              // an owner and a time of its own, which the post knows nothing
              // about. Same row the web profile builds.
              _SharedByStrip(
                sharedBy: shared.sharedBy,
                post: shared.post,
                // A share you didn't make isn't yours to undo. Whose profile
                // this is answers it: the tab only ever lists this profile's
                // shares.
                isMine: isSelf,
                onUnshared: () => setState(() => sharedPosts?.remove(shared)),
              ),
              PostCard(
                post: shared.post,
                clamp: true,
                // The share row above carries the only menu on this tab, as on
                // the web — acting on a share is not the same as acting on the
                // post under it.
                showMenu: false,
                // deleting the post takes the share with it
                onDeleted: () => setState(() => sharedPosts?.remove(shared)),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The Shares tab's own empty state.
  ///
  /// Not [_emptyState]: that one's artwork is about writing a post, which is
  /// the wrong prompt here — nothing on this tab is yours to write. Someone out
  /// with their phone is closer to what fills it.
  ///
  /// Your own tab gets a line telling you how to fill it; someone else's is
  /// just a fact about them, with nothing to act on.
  Widget _sharesEmptyState() {
    return Align(
      // Above the middle, for the same reason as _emptyState: the bottom nav
      // floats over this region, so dead centre reads low.
      alignment: const Alignment(0, -0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/no_shares.png',
            width: 200,
            cacheWidth: 600,
          ),
          const SizedBox(height: 12),
          Text(
            isSelf ? 'Nothing shared yet' : 'No shares yet',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          if (isSelf) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Text(
                'Posts you share to your profile will show up here.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // blue container header
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF00003C),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      // No SafeArea and no icon row: the pinned app bar above holds both, so
      // this block starts where the bar ends.
      child: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarImage(url: user!.avatarUrl, radius: 45),
                  const SizedBox(height: 20),
                  Text(
                    user!.username,
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  if (user!.fullName != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      user!.fullName!,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (user!.bio != null && user!.bio!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      user!.bio!,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        color: Colors.white,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                  SizedBox(height: 6),
                  Row(
                    children: [
                      _followCount(
                        followStats?.followerCount,
                        'follower',
                        FollowListKind.followers,
                      ),
                      SizedBox(width: 14),
                      _followCount(
                        followStats?.followingCount,
                        'following',
                        FollowListKind.following,
                      ),
                      // Your own profile gets Edit where someone else's gets
                      // Follow — the same slot, so the header doesn't shift
                      // shape depending on whose profile you're on.
                      if (isSelf) ...[
                        const Spacer(),
                        _HeaderPillButton(
                          label: 'Edit profile',
                          onTap: _openEditProfile,
                        ),
                      ] else if (followStats != null) ...[
                        const Spacer(),
                        _HeaderPillButton(
                          key: _followPillKey,
                          label: _followLabel,
                          // The settled state sits back; the invitation to
                          // act stands proud.
                          subdued: followStats!.isFollowing,
                          onTap: _toggleFollow,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "You shared · 2d ago", with the sharer's avatar and the share's own menu.
///
/// The web profile's share row, line for line: avatar, who and when, and a ⋯
/// at the end. On this tab the share is what you can act on, so that menu is
/// the row's — the card below it is drawn without one.
class _SharedByStrip extends StatelessWidget {
  final SharedBy sharedBy;
  final Post post;

  /// Whether the *share* is yours, which is what decides if undoing it is on
  /// the menu at all.
  final bool isMine;

  final VoidCallback onUnshared;

  const _SharedByStrip({
    required this.sharedBy,
    required this.post,
    required this.isMine,
    required this.onUnshared,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(userId: sharedBy.userId),
              ),
            ),
            child: AvatarImage(url: sharedBy.avatarUrl, radius: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: isMine ? 'You' : sharedBy.username,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: ' shared · ${_timeAgo(sharedBy.sharedAt)}'),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontSize: 12, color: kTextMuted),
            ),
          ),
          IconButton(
            onPressed: () => showSharedByActions(
              context,
              post: post,
              sharedBy: sharedBy,
              isMine: isMine,
              onUnshared: onUnshared,
            ),
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedMoreHorizontal,
              size: 20,
              color: Colors.grey.shade500,
              strokeWidth: 1.8,
            ),
            tooltip: 'Share options',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  // Same shape as the card's own stamp, so the two lines read as one clock.
  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 7) return '${date.day}/${date.month}/${date.year}';
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}

/// Keeps the profile's tab bar under the top of the viewport once the blue
/// header has scrolled past it.
class _ProfileTabBar extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _ProfileTabBar({required this.height, required this.child});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_ProfileTabBar oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
}

// neumorphic follow button and tab pill
const Color _kNeuFillDark = Color(0xFF000031);
const Color _kNeuFillLight = Color(0xFF0A0A48);
const Color _kNeuShadow = Color(0xFF00002B);
const Color _kNeuLight = Color(0xFF16165C);
const Color _kNeuShadowDeep = Color(0xFF00001A);

/// The action at the end of the profile header's stats row: Follow on someone
/// else's profile, Edit profile on your own.
///
/// [subdued] is the settled look — dimmer text on a shallower relief, for a
/// state you're already in rather than one being offered.
///
/// [dense] is the app bar's size: the same button, scaled to sit in a toolbar
/// beside the back arrow rather than at the end of the stats row. The relief
/// shrinks with it — a 5px shadow under a 30px pill reads as a smudge.
class _HeaderPillButton extends StatefulWidget {
  final String label;

  final bool subdued;

  final bool dense;

  final VoidCallback onTap;

  const _HeaderPillButton({
    super.key,
    required this.label,
    this.subdued = false,
    this.dense = false,
    required this.onTap,
  });

  @override
  State<_HeaderPillButton> createState() => _HeaderPillButtonState();
}

class _HeaderPillButtonState extends State<_HeaderPillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dense = widget.dense;
    final radius = dense ? 15.0 : 21.0;
    final padding = dense
        ? const EdgeInsets.symmetric(horizontal: 14, vertical: 7)
        : const EdgeInsets.symmetric(horizontal: 24, vertical: 12);
    // How far the pill stands off the surface, and how far it sinks when
    // pressed. Both scale with the button so the relief keeps its proportion.
    final relief = dense ? 3.0 : 5.0;
    final settled = dense ? 1.5 : 2.0;

    final label = Text(
      widget.label,
      style: GoogleFonts.poppins(
        fontSize: dense ? 12.5 : 14,
        fontWeight: FontWeight.w600,
        color: widget.subdued ? Colors.white70 : Colors.white,
      ),
    );

    final Widget body = _pressed
        ? NeuInset(
            radius: radius,
            padding: padding,
            depth: dense ? 4 : 7,
            well: _kBrandBlue,
            light: _kNeuLight,
            shadow: _kNeuShadowDeep,
            child: label,
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_kNeuFillDark, _kNeuFillLight],
              ),
              boxShadow: widget.subdued
                  ? [
                      BoxShadow(
                        color: _kNeuShadow,
                        offset: Offset(settled, settled),
                        blurRadius: settled * 2.5,
                      ),
                      BoxShadow(
                        color: _kNeuLight,
                        offset: Offset(-settled, -settled),
                        blurRadius: settled * 2.5,
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: _kNeuShadow,
                        offset: Offset(relief, relief),
                        blurRadius: relief * 2,
                      ),
                      BoxShadow(
                        color: _kNeuLight,
                        offset: Offset(-relief, -relief),
                        blurRadius: relief * 2,
                      ),
                    ],
            ),
            child: Padding(padding: padding, child: label),
          );

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      // The button travels into the surface as well as being shaded into it,
      // so the press is a movement and not only a repaint.
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        offset: Offset(0, _pressed ? 0.06 : 0),
        child: body,
      ),
    );
  }
}
