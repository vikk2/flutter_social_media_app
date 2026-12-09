import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/models/course.dart';
import 'package:kaifinn_mobile/screens/courses/course_detail_screen.dart';

class CourseCard extends StatelessWidget {
  final CourseSummary course;
  final VoidCallback? onTap;

  /// Already bought — a price on it would read as still for sale.
  final bool owned;

  const CourseCard({
    super.key,
    required this.course,
    this.onTap,
    this.owned = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CourseDetailScreen(courseId: course.id),
          ),
        );
      },
      child: Container(
        // Compact row card: the list shows more courses per screen.
        height: 128,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(10, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thumbnail on the left
            SizedBox(
              width: 116,
              child:
                  (course.thumbnailUrl != null &&
                      course.thumbnailUrl!.isNotEmpty)
                  ? Image.network(
                      course.thumbnailUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Image.asset(
                        'assets/images/illu1.jpg',
                        fit: BoxFit.cover,
                      ),
                    )
                  : Image.asset('assets/images/illu1.jpg', fit: BoxFit.cover),
            ),
            // Details on the right
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      course.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (course.instructorName != null) ...[
                      const SizedBox(height: 3),
                      // Tutor row: name + "Tutor" label
                      Row(
                        children: [
                          Text(
                            'By',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              course.instructorName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    // Duration under the tutor name
                    if (course.durationHours != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedClock01,
                            strokeWidth: 1.8,
                            color: Colors.grey.shade500,
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${course.durationHours!.toStringAsFixed(1)}h',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Spacer(),
                    // Bottom row: price — or that you own it — on the left,
                    // enrollment count on the right
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (owned)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const HugeIcon(
                                icon: HugeIcons.strokeRoundedTick02,
                                size: 13,
                                color: Color(0xFF00003C),
                                strokeWidth: 2.6,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Enrolled',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF00003C),
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            '\$${course.price.toStringAsFixed(2)}',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                        SizedBox(width: 6),
                        Icon(
                          Icons.person,
                          size: 13,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${course.enrollmentCount}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.black,
                            shape: BoxShape.circle,
                          ),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedArrowUpRight01,
                            strokeWidth: 2.0,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
