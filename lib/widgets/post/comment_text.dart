import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/user_service.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// Comment text with @mentions tinted, and tappable once the name resolves.
///
/// The pattern matches PostText.vue and pkg/notify's scanner. If the three
/// drift, a name that reads as a mention stops notifying — or notifies without
/// looking like one.
class CommentText extends StatefulWidget {
  const CommentText(this.content, {super.key, this.style});

  final String content;
  final TextStyle? style;

  @override
  State<CommentText> createState() => _CommentTextState();
}

class _CommentTextState extends State<CommentText> {
  static final RegExp _mention = RegExp(r'@([a-zA-Z0-9_.]+)');

  /// Null means looked up and not a user — tinted, but nothing to open.
  final Map<String, int?> _ids = {};
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(CommentText old) {
    super.didUpdateWidget(old);
    if (old.content != widget.content) _resolve();
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  /// After the text is on screen, not before it: a comment should never wait on
  /// a name lookup to be readable.
  Future<void> _resolve() async {
    final names = _mention
        .allMatches(widget.content)
        .map((m) => m.group(1)!)
        .toSet();

    for (final name in names) {
      final id = await UserService().getUserIdByUsername(name);
      if (!mounted) return;
      setState(() => _ids[name.toLowerCase()] = id);
    }
  }

  void _open(String username) {
    final id = _ids[username.toLowerCase()];
    if (id == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(userId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();

    final style =
        widget.style ?? GoogleFonts.poppins(fontSize: 14, height: 1.35);

    final children = <TextSpan>[];
    var cursor = 0;

    for (final match in _mention.allMatches(widget.content)) {
      if (match.start > cursor) {
        children.add(
          TextSpan(text: widget.content.substring(cursor, match.start)),
        );
      }

      final name = match.group(1)!;
      final id = _ids[name.toLowerCase()];

      TapGestureRecognizer? recognizer;
      if (id != null) {
        recognizer = TapGestureRecognizer()..onTap = () => _open(name);
        _recognizers.add(recognizer);
      }

      children.add(
        TextSpan(
          text: match[0],
          style: const TextStyle(
            color: _kBrandBlue,
            fontWeight: FontWeight.w500,
          ),
          recognizer: recognizer,
        ),
      );

      cursor = match.end;
    }

    if (cursor < widget.content.length) {
      children.add(TextSpan(text: widget.content.substring(cursor)));
    }

    return Text.rich(TextSpan(style: style, children: children));
  }
}
