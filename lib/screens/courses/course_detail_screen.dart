import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/models/course.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/course/enroll_swipe.dart';
import 'package:kaifinn_mobile/widgets/course/save_course_button.dart';
import 'package:kaifinn_mobile/services/course_services.dart';
import 'package:lottie/lottie.dart';

const Color _kBrandBlue = Color(0xFF00003C);

class CourseDetailScreen extends StatefulWidget {
  final int courseId;
  const CourseDetailScreen({required this.courseId, super.key});

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  CourseDetail? course;
  bool isLoading = true;
  String error = '';

  /// Held apart from [course] because the swipe moves it without refetching.
  bool isEnrolled = false;
  int enrollmentCount = 0;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final result = await CoursesService().getCourseDetail(widget.courseId);
      setState(() {
        course = result;
        isEnrolled = result.isEnrolled;
        enrollmentCount = result.enrollmentCount;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        error = 'Failed to load course';
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            size: 24,
            color: Colors.black87,
            strokeWidth: 2,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (course != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: SaveCourseButton(
                courseId: course!.id,
                initialSaved: course!.isSaved,
              ),
            ),
        ],
      ),
      // The bar is the way in; once you are enrolled there is nothing left to
      // buy, so it goes and the course gets the whole screen.
      bottomNavigationBar:
          (isLoading || error.isNotEmpty || course == null || isEnrolled)
          ? null
          : _enrollBar(),
      body: isLoading
          ? Center(
              child: Lottie.asset(
                'assets/animations/loading_kaifinn.json',
                width: 200,
              ),
            )
          : error.isNotEmpty
          ? Center(
              child: Text(
                error,
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course!.title,
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 5),
                  // the name is optional on the API, and force-unwrapping it
                  // took the whole screen down with it
                  if (course!.instructorName != null &&
                      course!.instructorName!.isNotEmpty)
                    Row(
                      children: [
                        Text(
                          'By',
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(width: 5),
                        Text(
                          course!.instructorName!,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  // The enroll bar is gone once you own the course, so this is
                  // what says you do. Under the attribution rather than beside
                  // the title, which keeps the full width for a long title.
                  if (isEnrolled) ...[
                    const SizedBox(height: 10),
                    _enrolledBadge(),
                  ],
                  SizedBox(height: 15),
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 12,
                          offset: Offset(10, 10),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SizedBox(
                      width: double.infinity,
                      child:
                          (course!.thumbnailUrl != null &&
                              course!.thumbnailUrl!.isNotEmpty)
                          ? Image.network(
                              course!.thumbnailUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  Image.asset('assets/images/illu1.jpg'),
                            )
                          : Image.asset(
                              'assets/images/illu1.jpg',
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                  SizedBox(height: 16),
                  if (course!.description != null &&
                      course!.description!.isNotEmpty)
                    Text(
                      course!.description!,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _infoPill(
                          HugeIcons.strokeRoundedClock01,
                          course!.durationHours != null
                              ? '${course!.durationHours!.toStringAsFixed(1)}h'
                              : '—',
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: _infoPill(
                          HugeIcons.strokeRoundedUserGroup,
                          '$enrollmentCount enrolled',
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 20),
                  Text(
                    'Course Preview',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 12,
                          offset: Offset(1, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 22,
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Introduction',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '7 minutes',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedPlayCircle02,
                            size: 28,
                            color: Colors.black,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 12,
                          offset: Offset(1, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 22,
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Lesson 2',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '9 minutes',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedPlayCircle02,
                            size: 28,
                            color: Colors.black,
                          ),
                        ],
                      ),
                    ),
                  ),
                  // last on the page, as on the web: who taught it matters
                  // after what it covers
                  if (course!.instructorName != null &&
                      course!.instructorName!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _instructorCard(),
                  ],
                ],
              ),
            ),
    );
  }

  /// Who is teaching it. Mirrors the web detail page's instructor block, down
  /// to the placeholder figures — there is no instructor endpoint yet, so the
  /// avatar is the default and the stats below the name are static.
  Widget _instructorCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(1, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // no instructor avatar on the API yet, so this is always the
            // default — same as the web
            const AvatarImage(url: null, radius: 44),
            const SizedBox(height: 14),
            Text(
              'Instructor',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              course!.instructorName!,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            if (course!.instructorBio != null &&
                course!.instructorBio!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                course!.instructorBio!,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            // static — no instructor rating or course-count endpoint yet
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 18,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 17,
                      color: Color(0xFFFBBF24),
                    ),
                    const SizedBox(width: 4),
                    _statValue('4.8'),
                    const SizedBox(width: 4),
                    _statLabel('rating'),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _statValue('50,000'),
                    const SizedBox(width: 4),
                    _statLabel('students'),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _statValue('12'),
                    const SizedBox(width: 4),
                    _statLabel('courses'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            // static — the API has no "teaching since" field
            Text(
              'Since 2017',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: Colors.grey.shade400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statValue(String text) => Text(
    text,
    style: GoogleFonts.poppins(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: Colors.black87,
    ),
  );

  Widget _statLabel(String text) => Text(
    text,
    style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade400),
  );

  /// The price and the way in, held on their own surface at the foot of the
  /// screen so they stay put while the course scrolls behind them.
  Widget _enrollBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Price',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade500,
                    ),
                  ),
                  Text(
                    course!.price == 0
                        ? 'Free'
                        : '\$${course!.price.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: _kBrandBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: EnrollSwipe(
                  // A hair below the white bar: the groove's bottom-right wall
                  // is a white highlight, and on pure white there is nothing
                  // for it to lift off, so the channel reads as flat.
                  surface: const Color(0xFFF1F4F9),
                  courseId: widget.courseId,
                  enrolled: isEnrolled,
                  price: course!.price,
                  onChanged: (enrolled, count) => setState(() {
                    isEnrolled = enrolled;
                    enrollmentCount = count;
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _enrolledBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: kNeuSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: neuExtruded(distance: 2, blur: 5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedTick02,
            size: 14,
            color: _kBrandBlue,
            strokeWidth: 2.6,
          ),
          const SizedBox(width: 5),
          Text(
            'Enrolled',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _kBrandBlue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoPill(List<List<dynamic>> icon, String label) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          HugeIcon(
            icon: icon,
            size: 16,
            color: Colors.black87,
            strokeWidth: 1.8,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
