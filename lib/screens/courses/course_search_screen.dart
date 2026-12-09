import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/course.dart';
import 'package:kaifinn_mobile/widgets/course/course_card.dart';

/// Find a course by title or instructor.
///
/// Filters the list the courses screen has already loaded rather than asking
/// the API: `/courses` has no query of its own — it returns the whole catalogue
/// — so there is nothing to send a search term to. That also makes this
/// instant, with no debounce or spinner to arrange. Swap the filter for a call
/// when the backend grows `/courses/search`, and the rest of the screen stands.
class CourseSearchScreen extends StatefulWidget {
  /// The catalogue as the courses screen has it. Passed in rather than fetched
  /// again: it is the same list, and refetching would only be a slower way to
  /// arrive at what the caller is already holding.
  final List<CourseSummary> courses;

  const CourseSearchScreen({required this.courses, super.key});

  @override
  State<CourseSearchScreen> createState() => _CourseSearchScreenState();
}

class _CourseSearchScreenState extends State<CourseSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _query => _controller.text.trim().toLowerCase();

  /// Title or instructor, because either is what someone types when looking
  /// for a course they half remember.
  List<CourseSummary> get _results {
    final query = _query;
    if (query.isEmpty) return const [];

    return widget.courses
        .where(
          (course) =>
              course.title.toLowerCase().contains(query) ||
              (course.instructorName ?? '').toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kNeuSurface,
      appBar: AppBar(
        backgroundColor: kNeuSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            strokeWidth: 1.8,
            color: Colors.black87,
          ),
          tooltip: 'Back',
        ),
        title: _field(),
        // The field is the title, so it keeps the room the actions would take.
        actions: const [SizedBox(width: 16)],
      ),
      body: _body(),
    );
  }

  /// The same carved box the people search uses, so the two read as one
  /// feature reached from two places.
  Widget _field() {
    return NeuInset(
      radius: 22,
      depth: 5,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          const HugeIcon(
            icon: HugeIcons.strokeRoundedSearch01,
            strokeWidth: 1.8,
            size: 18,
            color: kTextFaint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              style: GoogleFonts.poppins(fontSize: 15, color: Colors.black87),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: 'Search courses',
                hintStyle: GoogleFonts.poppins(fontSize: 15, color: kTextFaint),
              ),
            ),
          ),
          if (_controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                _controller.clear();
                _focus.requestFocus();
              },
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.close, size: 18, color: kTextFaint),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_query.isEmpty) {
      return _message(
        'Search courses',
        detail: 'Find a course by its title or instructor.',
      );
    }

    final results = _results;
    if (results.isEmpty) {
      return _message(
        'No courses found',
        detail: 'Nothing matching “${_controller.text.trim()}”.',
      );
    }

    return ListView.separated(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: results.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) => CourseCard(course: results[index]),
    );
  }

  /// The prompt before a search, and the shrug after one that found nothing.
  Widget _message(String title, {required String detail}) {
    return Align(
      alignment: const Alignment(0, -0.4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/search_course.png',
              width: 200,
              // The source runs several thousand pixels wide — decoding it
              // whole to paint 200 costs far more memory than the picture.
              cacheWidth: 600,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
            ),
          ],
        ),
      ),
    );
  }
}
