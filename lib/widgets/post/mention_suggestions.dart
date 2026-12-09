import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';

/// The @name being typed right now: where its @ sits, and what follows it.
///
/// Reads backwards from the caret to the nearest @ and refuses if anything
/// between them could not be part of a username — so an email address, or a
/// name already finished and followed by a space, does not reopen the picker.
({int start, String query})? activeMention(TextEditingValue value) {
  final caret = value.selection.baseOffset;
  if (caret < 0 || caret > value.text.length) return null;

  final upto = value.text.substring(0, caret);
  final at = upto.lastIndexOf('@');
  if (at == -1) return null;

  // an @ must start a word: mid-word means an email, not a mention
  if (at > 0 && !RegExp(r'\s').hasMatch(upto[at - 1])) return null;

  final token = upto.substring(at + 1);
  if (!RegExp(r'^[a-zA-Z0-9_.]*$').hasMatch(token)) return null;

  return (start: at, query: token);
}

/// The list of people offered while an @name is being typed.
///
/// Renders nothing when there is no active mention or nothing matches, so it
/// can be dropped into a column without reserving space. Shared by the comment
/// bar and both post composers, so the rule for what counts as a mention is
/// written once.
class MentionSuggestions extends StatefulWidget {
  const MentionSuggestions({
    super.key,
    required this.controller,
    this.maxHeight = 220,
    this.border = true,
  });

  final TextEditingController controller;
  final double maxHeight;

  /// The comment bar wants a hairline against the field above it; a composer
  /// sitting in a scroll view does not.
  final bool border;

  @override
  State<MentionSuggestions> createState() => _MentionSuggestionsState();
}

class _MentionSuggestionsState extends State<MentionSuggestions> {
  List<User> _matches = [];
  Timer? _debounce;
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged() {
    final active = activeMention(widget.controller.value);
    if (active == null) {
      if (_matches.isNotEmpty) setState(() => _matches = []);
      return;
    }

    _debounce?.cancel();
    final ticket = ++_latest;

    // debounced, and stale answers are dropped: a fast typist outruns the
    // network, and a late reply for "vi" must not replace the list for "visal"
    _debounce = Timer(const Duration(milliseconds: 180), () async {
      final users = await UserService().searchUsers(active.query);
      if (!mounted || ticket != _latest) return;
      setState(() => _matches = users);
    });
  }

  // Swaps the half-typed name for the chosen one and puts the caret after it.
  void _pick(User user) {
    final active = activeMention(widget.controller.value);
    if (active == null) return;

    final text = widget.controller.text;
    final caret = widget.controller.value.selection.baseOffset;
    final replaced =
        '${text.substring(0, active.start)}@${user.username} ${text.substring(caret)}';

    widget.controller.value = TextEditingValue(
      text: replaced,
      selection: TextSelection.collapsed(
        offset: active.start + user.username.length + 2,
      ),
    );

    setState(() => _matches = []);
  }

  @override
  Widget build(BuildContext context) {
    if (_matches.isEmpty) return const SizedBox.shrink();

    return Container(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: widget.border ? null : BorderRadius.circular(16),
        border: widget.border
            ? Border(top: BorderSide(color: Colors.grey.shade200))
            : Border.all(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: _matches.length,
        itemBuilder: (context, index) {
          final user = _matches[index];

          return InkWell(
            onTap: () => _pick(user),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  AvatarImage(url: user.avatarUrl, radius: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      user.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
