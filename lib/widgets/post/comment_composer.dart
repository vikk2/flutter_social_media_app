import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/widgets/post/mention_suggestions.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// The bar you write a comment or a reply in: an outlined field and a send
/// button, pinned to the bottom of whatever shows it.
///
/// Shared by the post detail screen and the discussion sheet so the two can't
/// drift apart again. The caller owns the controller and the submit, since
/// each posts to a different place.
class CommentComposer extends StatefulWidget {
  final TextEditingController controller;

  /// What the field says when empty — "Add a comment...", "Reply to X...".
  final String hintText;

  /// Called when the send button is tapped. Never fires while the field is
  /// empty or [isSubmitting] is set.
  final VoidCallback onSubmit;

  /// Swaps the send icon for a spinner and blocks a second tap.
  final bool isSubmitting;

  final FocusNode? focusNode;

  /// The post detail wraps this in its own SafeArea handling; the sheet does
  /// not, so it asks for one here.
  final bool useSafeArea;

  const CommentComposer({
    required this.controller,
    required this.hintText,
    required this.onSubmit,
    this.isSubmitting = false,
    this.focusNode,
    this.useSafeArea = true,
    super.key,
  });

  @override
  State<CommentComposer> createState() => _CommentComposerState();
}

class _CommentComposerState extends State<CommentComposer> {
  @override
  Widget build(BuildContext context) {
    // Rebuilds on every keystroke so the send button can enable itself without
    // the caller having to setState.
    final bar = ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, child) {
        final canSend = value.text.trim().isNotEmpty && !widget.isSubmitting;

        return Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  cursorColor: _kBrandBlue,
                  minLines: 1,
                  maxLines: 4,
                  style: GoogleFonts.poppins(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey.shade400,
                    ),
                    border: _border(Colors.grey.shade300),
                    enabledBorder: _border(Colors.grey.shade300),
                    focusedBorder: _border(_kBrandBlue),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: canSend ? widget.onSubmit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _kBrandBlue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                child: widget.isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const HugeIcon(
                        icon: HugeIcons.strokeRoundedChatUpload,
                        strokeWidth: 1.8,
                      ),
              ),
            ],
          ),
        );
      },
    );

    // the picker sits ABOVE the bar: the field is pinned to the bottom of the
    // screen, so a list under it would be behind the keyboard
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MentionSuggestions(controller: widget.controller),
        bar,
      ],
    );

    return widget.useSafeArea ? SafeArea(top: false, child: content) : content;
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: BorderSide(color: color),
  );
}
