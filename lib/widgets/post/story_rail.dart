import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// One card in the rail.
///
/// [cover] stands in for the story's media, which has no endpoint yet, so the
/// mock cards get a gradient instead. `avatarUrl` is null for the same reason —
/// the pill avatar falls back to the default one.
class Story {
  final String name;
  final String? avatarUrl;
  final bool seen;
  final List<Color> cover;

  const Story({
    required this.name,
    required this.cover,
    this.avatarUrl,
    this.seen = false,
  });
}

/// Placeholder stories. Replace with the real list once /stories exists.
const List<Story> _mockStories = [
  Story(name: 'roth', cover: [Color(0xFF3B49F5), Color(0xFF2F1FBF)]),
  Story(name: 'thida', cover: [Color(0xFFF2665A), Color(0xFFE8443C)]),
  Story(name: 'Sophea', cover: [Color(0xFF8B5CF6), Color(0xFF5B2ED6)]),
  Story(
    name: 'LyHeng',
    cover: [Color(0xFF16A394), Color(0xFF0E7C74)],
    seen: true,
  ),
  Story(
    name: 'Dymond',
    cover: [Color(0xFFF6A93B), Color(0xFFE07C1F)],
    seen: true,
  ),
  Story(
    name: 'Chea',
    cover: [Color(0xFFEC4899), Color(0xFFBE1D6E)],
    seen: true,
  ),
];

/// Horizontal story rail above the feed, matching the web app's cards: a tall
/// rounded cover with the poster's name on a white pill at the bottom.
///
/// UI only: tapping a card just tells you stories aren't wired up yet.
class StoryRail extends StatelessWidget {
  const StoryRail({super.key});

  static const double _cardWidth = 114;
  static const double _cardHeight = 164;
  static const double _cardRadius = 26;

  static const double _pillInset = 8;
  static const double _pillAvatar = 24; // diameter
  static const double _pillTextSize = 12;
  static const double _pillHeight = _pillAvatar + 6; // avatar + padding

  void _comingSoon(BuildContext context, String message) {
    showNeuSnack(context, message, tone: NeuSnackTone.info);
  }

  /// The card shell: rounded cover with [overlay] pinned to its bottom-left.
  Widget _card({
    required double height,
    required Widget cover,
    required Widget overlay,
  }) {
    return SizedBox(
      width: _cardWidth,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_cardRadius),
              child: cover,
            ),
          ),
          Positioned(
            left: _pillInset,
            right: _pillInset,
            bottom: _pillInset,
            child: overlay,
          ),
        ],
      ),
    );
  }

  /// Small ringed avatar that sits inside the name pill.
  Widget _pillAvatarRing(String? url, {required bool seen}) {
    return Container(
      width: _pillAvatar,
      height: _pillAvatar,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: seen
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)],
              ),
        color: seen ? Colors.grey.shade300 : null,
      ),
      child: AvatarImage(url: url, radius: _pillAvatar / 2 - 1.5),
    );
  }

  /// White pill with the poster's avatar and name, like the web cards.
  Widget _namePill(BuildContext context, Story story) {
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_pillHeight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillAvatarRing(story.avatarUrl, seen: story.seen),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              story.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: _pillTextSize,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Your story": the current user's avatar as the cover, with the + button
  /// the web app puts in the bottom-left corner.
  Widget _yourStory(BuildContext context, double height) {
    return _card(
      height: height,
      cover: UserAvatar(
        borderRadius: BorderRadius.circular(_cardRadius),
        width: _cardWidth,
        height: height,
        // The whole card is one "add a story" target, so the avatar must not
        // steal the tap to open the profile.
        onTap: () => _comingSoon(context, "Adding a story isn't wired up yet."),
      ),
      overlay: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: _kBrandBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.add, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }

  Widget _storyCard(BuildContext context, Story story, double height) {
    return _card(
      height: height,
      // Stands in for the story's media until there is one to load.
      cover: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: story.seen
                ? [
                    story.cover.first.withValues(alpha: 0.55),
                    story.cover.last.withValues(alpha: 0.55),
                  ]
                : story.cover,
          ),
        ),
      ),
      overlay: _namePill(context, story),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The pill is inside the card, so a large OS text size has to push the
    // whole card taller rather than overflow it.
    final pillExtent = math.max(
      _pillHeight,
      MediaQuery.textScalerOf(context).scale(_pillTextSize) * 1.5 + 6,
    );
    final cardHeight = _cardHeight + (pillExtent - _pillHeight);

    return SizedBox(
      height: cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _mockStories.length + 1,
        separatorBuilder: (context, index) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          if (index == 0) return _yourStory(context, cardHeight);

          final story = _mockStories[index - 1];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _comingSoon(
              context,
              "${story.name}'s story isn't wired up yet.",
            ),
            child: _storyCard(context, story, cardHeight),
          );
        },
      ),
    );
  }
}
