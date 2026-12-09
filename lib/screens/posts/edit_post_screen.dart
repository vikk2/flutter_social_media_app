import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/links.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/services/links_service.dart';
import 'package:kaifinn_mobile/widgets/post/link_preview_card.dart';
import 'package:kaifinn_mobile/widgets/post/mention_suggestions.dart';
// neuConfirmDialog lives beside the discussion sheet, which is where the app's
// other confirms already come from
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart';
import 'package:kaifinn_mobile/services/posts_service.dart';

const Color _kBrandBlue = Color(0xFF00003C);

class EditPostScreen extends StatefulWidget {
  const EditPostScreen({super.key, required this.post});

  final Post post;

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  late final TextEditingController _contentController;
  bool _isSaving = false;

  LinkPreview? _link;
  bool _linkLoading = false;
  String _selectedUrl = '';
  String _linkPreviewedUrl = '';
  bool _previewOff = false;
  Timer? _linkTimer;

  List<String> get _linkCandidates => findUrls(_contentController.text);
  String get _activeUrl => _previewOff ? '' : _selectedUrl;

  // Matches the API's max=500; the counter turns red rather than truncating,
  // so nothing the author typed disappears without them seeing it.
  static const int _maxContent = 500;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(text: widget.post.content);

    // Start on the link the post already has, so opening the editor and saving
    // straight away changes nothing — and no request is made for a card that
    // is already here.
    _link = widget.post.link;
    final current = widget.post.link?.url;
    final urls = findUrls(widget.post.content);
    _selectedUrl = current != null && urls.contains(current)
        ? current
        : (urls.isEmpty ? '' : urls.first);
    _linkPreviewedUrl = _link != null ? _selectedUrl : '';
    _previewOff = urls.isNotEmpty && widget.post.link == null;
  }

  void _onContentChanged() {
    final urls = _linkCandidates;
    if (!urls.contains(_selectedUrl)) {
      _selectedUrl = urls.isEmpty ? '' : urls.first;
    }

    final url = _activeUrl;
    if (url.isEmpty) {
      _linkTimer?.cancel();
      setState(() {
        _link = null;
        _linkLoading = false;
      });
      return;
    }
    if (_link != null && url == _linkPreviewedUrl) return;

    _linkTimer?.cancel();
    setState(() => _linkLoading = true);
    _linkTimer = Timer(const Duration(milliseconds: 600), () async {
      final preview = await LinksService().fetchPreview(url);
      if (!mounted || _activeUrl != url) return;
      setState(() {
        _link = preview;
        _linkPreviewedUrl = preview == null ? '' : url;
        _linkLoading = false;
      });
    });
  }

  void _removeLink() {
    _linkTimer?.cancel();
    setState(() {
      _previewOff = true;
      _link = null;
      _linkLoading = false;
    });
  }

  @override
  void dispose() {
    _linkTimer?.cancel();
    _contentController.dispose();
    super.dispose();
  }

  String get _text => _contentController.text;
  bool get _changed =>
      _text != widget.post.content ||
      _activeUrl != (widget.post.link?.url ?? '');
  int get _remaining => _maxContent - _text.characters.length;

  bool get _canSave =>
      _changed &&
      !_isSaving &&
      _remaining >= 0 &&
      (_text.trim().isNotEmpty || widget.post.images.isNotEmpty);

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _isSaving = true);

    final navigator = Navigator.of(context);

    try {
      final saved = await PostsService().updatePost(
        widget.post.id,
        _text,
        linkUrl: _link != null ? _activeUrl : null,
      );
      // Before the pop, while the context still resolves an overlay. The card
      // is inserted into the root one, so it survives this route going away.
      if (mounted) showNeuSnack(context, 'Changes saved');
      navigator.pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      showNeuSnack(
        context,
        'Failed to save changes',
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_changed || _isSaving) return true;

    final discard = await neuConfirmDialog(
      context,
      icon: HugeIcons.strokeRoundedCancel01,
      title: 'Discard changes?',
      message: 'Your edits to this post won’t be saved.',
      confirmLabel: 'Discard',
    );
    return discard == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard()) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          leading: IconButton(
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedCancel01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            onPressed: () async {
              final navigator = Navigator.of(context);
              if (await _confirmDiscard()) navigator.pop();
            },
          ),
          title: Text(
            'Edit post',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: TextButton(
                  onPressed: _canSave ? _save : null,
                  child: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          'Save',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _canSave
                                ? _kBrandBlue
                                : Colors.grey.shade400,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NeuInset(
                radius: 28,
                depth: 7,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                child: TextField(
                  controller: _contentController,
                  maxLines: 8,
                  minLines: 4,
                  autofocus: true,
                  cursorColor: _kBrandBlue,
                  // same as the composer: the field itself reports taps landing
                  // outside it, which a detector wrapped round the body cannot
                  // see once the scroll view has taken them
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  onChanged: (_) {
                    setState(() {});
                    _onContentChanged();
                  },
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: "What's on your mind?",
                    border: InputBorder.none,
                    isCollapsed: true,
                    hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: MentionSuggestions(
                  controller: _contentController,
                  border: false,
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(top: 8, right: 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$_remaining',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _remaining < 0
                          ? const Color(0xFFE53935)
                          : Colors.grey.shade500,
                    ),
                  ),
                ),
              ),

              if (_linkLoading) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Loading link preview…',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ] else if (_link != null) ...[
                const SizedBox(height: 12),
                LinkPreviewCard(
                  link: _link!,
                  editable: true,
                  compact: widget.post.images.isNotEmpty,
                  onRemove: _removeLink,
                ),
              ],

              if (widget.post.images.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 100,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.post.images.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(
                          widget.post.images[index],
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 100,
                            height: 100,
                            color: Colors.grey.shade200,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Photos can’t be changed after posting.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
