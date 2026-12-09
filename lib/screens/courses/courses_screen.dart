import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/course.dart';
import 'package:kaifinn_mobile/screens/courses/course_detail_screen.dart';
import 'package:kaifinn_mobile/screens/courses/course_search_screen.dart';
import 'package:kaifinn_mobile/services/course_services.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/course/course_card.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

// brand-600, the same primary the web app uses behind its course banners
const Color _kBrandBlue = Color(0xFF00003C);
// brand-50, the tint behind the instructor avatars
const Color _kBrandTint = Color(0xFFEEEEF4);

// Smaller than the shared 20: this page stacks three headings close to their
// rails, where that size reads as oversized.
const double _kSectionHeadingSize = 16;

// How far the page's content is held off the screen edge. Carried by the items
// themselves rather than by the list, so a rail can opt out and run edge to
// edge — see [_CoursesScreenState._featuredRail].
const double _kSideMargin = 16;

// Placeholder instructors to flesh out the rail until there's an endpoint for
// them — the same list the web page pads with.
const List<String> _fakeInstructors = [
  'Vichea',
  'Heng Heng',
  'Dymond',
  'Liminh',
  'Nita',
  'RaChit',
  'Sambath',
  'Nary',
];

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  List<CourseSummary> courses = [];
  bool isLoading = true;
  String error = '';

  // Less than a full viewport so the next card peeks in, hinting that the
  // rail scrolls. PageView (rather than a plain ListView) so it snaps.
  final PageController _heroController = PageController(viewportFraction: 0.88);

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  Future<void> _loadCourses() async {
    setState(() {
      isLoading = true;
      error = '';
    });
    try {
      final result = await CoursesService().getCourses();
      setState(() {
        courses = result;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        error = 'Failed to load courses';
        isLoading = false;
      });
    }
  }

  // The first few courses double as promo banners, same as the web page.
  Widget _featuredRail() {
    final featured = courses.take(3).toList();
    if (featured.isEmpty) return const SizedBox.shrink();

    // The rail runs off the right edge of the screen rather than stopping at a
    // margin — the list around it carries no side padding, and everything that
    // needs one adds it. The left margin is kept, though: at rest the banner
    // lines up with the headings and cards under it, and only the scrolling
    // runs out of the page.
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth * 0.88 - _kSideMargin;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _kSideMargin),
              child: Text(
                'Course for you',
                style: sectionHeading(fontSize: _kSectionHeadingSize),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: cardWidth * 9 / 16, // 16:9, like the web banners
              child: PageView.builder(
                controller: _heroController,
                padEnds: false,
                itemCount: featured.length,
                // On the left of every page, not just the first: each banner
                // snaps to the same margin, so the rail never lands flush
                // against the edge halfway through.
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(left: _kSideMargin),
                  child: _heroCard(featured[index]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _heroCard(CourseSummary course) {
    final thumbnail = course.thumbnailUrl;
    final hasThumbnail = thumbnail != null && thumbnail.isNotEmpty;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CourseDetailScreen(courseId: course.id),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // brand blue shows through wherever the artwork doesn't reach
            const ColoredBox(color: _kBrandBlue),
            if (hasThumbnail)
              Image.network(
                thumbnail,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Image.asset('assets/images/illu1.jpg', fit: BoxFit.cover),
              )
            else
              Image.asset('assets/images/illu1.jpg', fit: BoxFit.cover),
            // scrim so the title stays readable over a busy thumbnail
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: const [0.0, 0.55, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: 0.75),
                    Colors.black.withValues(alpha: 0.20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        course.price == 0
                            ? 'Free'
                            : '\$${course.price.toStringAsFixed(2)}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      if (course.instructorName != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'By ${course.instructorName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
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

  /// Instructors named by the loaded courses, in order, padded out with the
  /// placeholder names so the rail never looks half-empty.
  List<String> get _instructors {
    final seen = <String>{};
    final names = <String>[];

    void add(String? name) {
      if (name != null && name.isNotEmpty && seen.add(name)) names.add(name);
    }

    for (final course in courses) {
      add(course.instructorName);
    }
    _fakeInstructors.forEach(add);

    return names;
  }

  Widget _instructorsRail() {
    final instructors = _instructors;
    if (instructors.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _kSideMargin),
          child: Text(
            'Instructors',
            style: sectionHeading(fontSize: _kSectionHeadingSize),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            // The rail's own margin rather than the list's: the first and last
            // face are held off the edge, but the row scrolls out of the
            // margin instead of stopping at it.
            padding: const EdgeInsets.symmetric(horizontal: _kSideMargin),
            itemCount: instructors.length,
            separatorBuilder: (context, index) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              return SizedBox(
                width: 76,
                child: Column(
                  children: [
                    // no instructor avatars from the API yet, so everyone gets
                    // the default one
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: _kBrandTint,
                        borderRadius: BorderRadius.circular(24),
                        image: const DecorationImage(
                          image: kDefaultAvatar,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      instructors[index],
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// An ordinary item, held off the screen edge. Everything on the page uses
  /// this except the rails, which reach the edge on purpose.
  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _kSideMargin),
    child: child,
  );

  // No padding of its own: the list's 12 separator already sits above it, and
  // the instructor rail leaves its own slack below the names.
  Widget _browseAllHeading() {
    return Text(
      'Browse all courses',
      style: sectionHeading(fontSize: _kSectionHeadingSize),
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
              'Courses',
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
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedNotification01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            onPressed: () {},
          ),
          IconButton(
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedSearch01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            tooltip: 'Search courses',
            // Nothing to search until the catalogue is in — the search screen
            // filters the list this one is holding.
            onPressed: courses.isEmpty
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          CourseSearchScreen(courses: courses),
                    ),
                  ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCourses,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : error.isNotEmpty
            ? Center(
                child: Text(
                  error,
                  style: GoogleFonts.poppins(color: Colors.blueGrey),
                ),
              )
            : courses.isEmpty
            ? Center(
                child: Text(
                  'No courses yet',
                  style: GoogleFonts.poppins(color: Colors.blueGrey),
                ),
              )
            : ListView.separated(
                // No side padding here — each item brings its own, so the
                // featured rail can run edge to edge while the rest lines up
                // on _kSideMargin.
                padding: EdgeInsets.fromLTRB(
                  0,
                  kScreenTopGap,
                  0,
                  bottomContentGap(context),
                ),
                // slots 0-2 are the rails and the list heading; the rest is
                // the course list
                itemCount: courses.length + 3,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) => switch (index) {
                  0 => _featuredRail(),
                  1 => _instructorsRail(),
                  2 => _inset(_browseAllHeading()),
                  _ => _inset(CourseCard(course: courses[index - 3])),
                },
              ),
      ),
    );
  }
}
