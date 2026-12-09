import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';

const Color _kBrandBlue = Color(0xFF00003C);

/// Find someone by name.
///
/// People only, because `/users/search` is the only search the API has — posts
/// and courses have nothing behind them yet. The screen is written so a second
/// kind of result can be added beside this list rather than around it.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  Timer? _debounce;

  /// Which request is the current one. A fast typist outruns the network, so a
  /// late reply for "vi" must not land on top of the list for "visal".
  int _latest = 0;

  List<User> _results = [];

  /// True from the keystroke until its results land — not just while the
  /// request is in flight, or the list would sit there stale through the
  /// debounce looking like an answer to what was just typed.
  bool _searching = false;

  /// What the list on screen is an answer to. Kept apart from the field so the
  /// empty state names the search that found nothing, even as you keep typing.
  String _asked = '';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    final query = _controller.text.trim();
    _debounce?.cancel();

    // Cleared: back to the prompt, and no request for the empty string.
    if (query.isEmpty) {
      _latest++;
      setState(() {
        _results = [];
        _searching = false;
        _asked = '';
      });
      return;
    }

    setState(() => _searching = true);
    final ticket = ++_latest;

    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final users = await UserService().searchUsers(query, limit: 25);
      if (!mounted || ticket != _latest) return;
      setState(() {
        _results = users;
        _searching = false;
        _asked = query;
      });
    });
  }

  void _openProfile(User user) {
    // The keyboard would otherwise ride along on top of the profile.
    _focus.unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ProfileScreen(userId: user.id)),
    );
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

  /// The search box: carved into the surface, the same groove the auth forms
  /// and the profile editor use for an input.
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
              // The screen exists to be typed into — anything else is a tap
              // the user has to spend before they can start.
              autofocus: true,
              textInputAction: TextInputAction.search,
              style: GoogleFonts.poppins(fontSize: 15, color: Colors.black87),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: 'Search people',
                hintStyle: GoogleFonts.poppins(fontSize: 15, color: kTextFaint),
              ),
            ),
          ),
          // Only worth the space once there is something to clear.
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
    if (_controller.text.trim().isEmpty) {
      return _message(
        'Search for someone',
        detail: 'Find people by their username or name.',
      );
    }

    // The old results stay on screen underneath rather than being torn down for
    // a spinner: every keystroke would otherwise blank the list.
    if (_searching && _results.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: _kBrandBlue));
    }

    if (_results.isEmpty) {
      return _message('No people found', detail: 'Nobody matching “$_asked”.');
    }

    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _results.length,
      itemBuilder: (context, index) => _row(_results[index]),
    );
  }

  /// The same row the follower list builds — avatar, who they are, and a
  /// chevron saying the row goes somewhere.
  Widget _row(User user) {
    final fullName = user.fullName;

    return InkWell(
      onTap: () => _openProfile(user),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            AvatarImage(url: user.avatarUrl, radius: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    user.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  if (fullName != null)
                    Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: kTextMuted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 20, color: kTextFaint),
          ],
        ),
      ),
    );
  }

  /// The prompt before a search, and the shrug after one that found nobody.
  Widget _message(String title, {required String detail}) {
    return Align(
      alignment: const Alignment(0, -0.4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/userGlass.png',
              width: 180,
              // The source runs several thousand pixels wide — decoding it
              // whole to paint 180 costs far more memory than the picture.
              cacheWidth: 540,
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
