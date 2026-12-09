import 'dart:io';
import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';

import 'package:kaifinn_mobile/config/links.dart';
import 'package:kaifinn_mobile/config/media.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/services/posts_service.dart';
import 'package:kaifinn_mobile/models/post.dart';
import 'package:kaifinn_mobile/widgets/post/mention_suggestions.dart';
import 'package:kaifinn_mobile/screens/posts/media_preview_screen.dart';
import 'package:kaifinn_mobile/services/links_service.dart';
import 'package:kaifinn_mobile/services/upload_service.dart';
import 'package:kaifinn_mobile/widgets/post/link_preview_card.dart';
import 'package:kaifinn_mobile/widgets/post/video_thumbnail.dart';

const Color _kBrandBlue = Color(0xFF00003C);

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _contentController = TextEditingController();
  final List<File> _pickedImages = [];
  final List<String> _uploadedUrls = [];

  /// Parallel to _pickedImages: whether each attachment is a clip. Kept beside
  /// the file rather than sniffed from its path, since the picker already knows.
  final List<bool> _pickedIsVideo = [];
  bool _isUploadingImage = false;
  bool _isPosting = false;

  // --- the link the post will carry -------------------------------------
  LinkPreview? _link;
  bool _linkLoading = false;

  /// Which link the card is for — the URL as written, since the preview's own
  /// url is the one after redirects and can differ.
  String _selectedUrl = '';

  /// A link is worth posting without a card sometimes; kept separate from the
  /// selection so turning the preview back on remembers which link it was.
  bool _previewOff = false;
  Timer? _linkTimer;

  List<String> get _linkCandidates => findUrls(_contentController.text);
  String get _activeUrl => _previewOff ? '' : _selectedUrl;

  // Matches the API's max=10 on image_urls; picking more would only fail
  // validation after the uploads had already gone through.
  static const int _maxImages = 10;

  @override
  void dispose() {
    _linkTimer?.cancel();
    _contentController.dispose();
    super.dispose();
  }

  /// Runs on every keystroke. The fetch itself is debounced 600ms so a URL is
  /// read once the author stops typing it, not letter by letter through the
  /// middle of a hostname.
  void _onContentChanged() {
    final urls = _linkCandidates;

    // keep the selection pointing at a link that is still in the text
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
    _linkTimer = Timer(const Duration(milliseconds: 600), () => _loadLink(url));
  }

  /// The URL the card on screen was fetched for, so an unchanged one is not
  /// fetched again on the next keystroke.
  String _linkPreviewedUrl = '';

  Future<void> _loadLink(String url) async {
    final preview = await LinksService().fetchPreview(url);
    if (!mounted) return;
    // the author may have moved on while that was in flight
    if (_activeUrl != url) return;
    setState(() {
      _link = preview;
      _linkPreviewedUrl = preview == null ? '' : url;
      _linkLoading = false;
    });
  }

  void _choosePreview(String url) {
    setState(() {
      _previewOff = false;
      _selectedUrl = url;
    });
    _onContentChanged();
  }

  /// Posts the link as text only. The URL stays in the post — this drops the
  /// card, not the link.
  void _removeLink() {
    _linkTimer?.cancel();
    setState(() {
      _previewOff = true;
      _link = null;
      _linkLoading = false;
    });
  }

  // pick image
  Future<void> _pickImage() async {
    if (_pickedImages.length >= _maxImages) return;

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (pickedFile == null) return;

    // Checked after the re-encode above, which is what the server will see —
    // measuring the original would refuse pictures that upload fine.
    final file = File(pickedFile.path);
    if (await file.length() > kMaxImageBytes) {
      if (!mounted) return;
      showNeuSnack(
        context,
        'Images must be under ${kMaxImageMb}MB',
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
      return;
    }

    await _attach(file, isVideo: false);
  }

  // pick video and check size (max 100MB) before upload
  Future<void> _pickVideo() async {
    if (_pickedImages.length >= _maxImages) return;

    final picker = ImagePicker();
    final pickedFile = await picker.pickVideo(source: ImageSource.gallery);
    if (pickedFile == null) return;

    final file = File(pickedFile.path);
    if (await file.length() > kMaxVideoBytes) {
      if (!mounted) return;
      showNeuSnack(
        context,
        'Videos must be under ${kMaxVideoMb}MB',
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
      return;
    }

    await _attach(file, isVideo: true);
  }

  Future<void> _attach(File file, {required bool isVideo}) async {
    setState(() {
      _pickedImages.add(file);
      _pickedIsVideo.add(isVideo);
      _isUploadingImage = true;
    });

    try {
      final url = await UploadService().uploadPostMedia(file);
      setState(() => _uploadedUrls.add(url));
    } catch (e) {
      setState(() {
        final index = _pickedImages.indexOf(file);
        if (index != -1) {
          _pickedImages.removeAt(index);
          _pickedIsVideo.removeAt(index);
        }
      });
      if (mounted) {
        showNeuSnack(context, 'Failed to upload', tone: NeuSnackTone.error);
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  void _previewMedia(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MediaPreviewScreen(
          // everything attached, so a set can be checked in one pass
          files: _pickedImages,
          isVideo: _pickedIsVideo,
          initialIndex: index,
        ),
      ),
    );
  }

  void _removeImage(int index) {
    setState(() {
      _pickedImages.removeAt(index);
      _pickedIsVideo.removeAt(index);
      _uploadedUrls.removeAt(index);
    });
  }

  Future<void> _submitPost() async {
    if (_contentController.text.trim().isEmpty && _uploadedUrls.isEmpty) return;

    // The screen pops on success; the keyboard shouldn't be the last thing
    // still animating when it does.
    FocusScope.of(context).unfocus();

    setState(() => _isPosting = true);

    try {
      await PostsService().createPost(
        _contentController.text.trim(),
        _uploadedUrls,
        linkUrl: _link != null ? _activeUrl : null,
      );
      if (!mounted) return;
      // Raised before the pop, while this context is still mounted — the card
      // lives in the root overlay, so it outlives the route and lands on the
      // feed. aboveNav is true for the same reason: by the time it is read,
      // the screen underneath it is a tab with the nav bar.
      showNeuSnack(context, 'Post published');
      Navigator.pop(context, true); // pop with a signal to refresh the feed
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(
        context,
        e.toString().replaceAll('Exception: ', ''),
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
    } finally {
      if (mounted) setState(() => _isPosting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPost =
        (_contentController.text.trim().isNotEmpty ||
            _uploadedUrls.isNotEmpty) &&
        !_isPosting &&
        !_isUploadingImage;

    return Scaffold(
      // The inset field only reads against a tinted surface, so the screen
      // shares the same one instead of staying white.
      appBar: AppBar(
        elevation: 0,
        leading: IconButton(
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedCancel01,
            strokeWidth: 1.8,
            color: Colors.black87,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'New post',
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
                onPressed: canPost ? _submitPost : null,
                child: _isPosting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Post',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: canPost ? _kBrandBlue : Colors.grey.shade400,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
      // Tapping anywhere off the field puts the keyboard away, the same way the
      // detail screen closes its comment box. Translucent so the thumbnails,
      // the link chips and their remove buttons still take their own taps.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Text area sunken into the surface.
              NeuInset(
                radius: 28,
                depth: 7,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                child: TextField(
                  controller: _contentController,
                  maxLines: 6,
                  minLines: 4,
                  cursorColor: const Color(0xFF00003C),
                  // The field reports taps that land outside itself, which is
                  // more reliable than a detector wrapped round the body: the
                  // scroll view and the tiles inside it take a tap before any
                  // parent sees it.
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  onChanged: (_) {
                    setState(() {}); // refresh canPost state as user types
                    _onContentChanged();
                  },
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: "Describe your post...",
                    border: InputBorder.none,
                    isCollapsed: true,
                    hintStyle: GoogleFonts.poppins(color: Colors.grey.shade400),
                  ),
                ),
              ),

              // Directly under the field, so the list appears where the name is
              // being typed. Renders nothing when no @ is in progress.
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: MentionSuggestions(
                  controller: _contentController,
                  border: false,
                ),
              ),

              // The link card the post will carry — one, for the link the author
              // picked. Several links means choosing; the first is the default.
              if (_linkCandidates.isNotEmpty) ...[
                const SizedBox(height: 16),

                if (_linkCandidates.length > 1) ...[
                  Text(
                    'PREVIEW',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                      color: Colors.grey.shade500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final url in _linkCandidates)
                        GestureDetector(
                          onTap: () => _choosePreview(url),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: url == _activeUrl
                                  ? const Color(0xFF00003C)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Text(
                              Uri.tryParse(
                                    url,
                                  )?.host.replaceFirst('www.', '') ??
                                  url,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: url == _activeUrl
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],

                if (_linkLoading)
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
                  )
                else if (_link != null)
                  LinkPreviewCard(
                    link: _link!,
                    editable: true,
                    // matches how the post will render: attachments push the
                    // card down to a row so the two do not compete
                    compact: _uploadedUrls.isNotEmpty,
                    onRemove: _removeLink,
                  ),
              ],

              // Image thumbnails below the card.
              if (_pickedImages.isNotEmpty) ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _pickedImages.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Stack(
                          children: [
                            // a look at what was picked, before it goes out
                            GestureDetector(
                              onTap: () => _previewMedia(index),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: _pickedIsVideo[index]
                                    ? SizedBox(
                                        width: 120,
                                        height: 120,
                                        child: VideoThumbnail.file(
                                          _pickedImages[index],
                                          badgeSize: 34,
                                        ),
                                      )
                                    : Image.file(
                                        _pickedImages[index],
                                        width: 120,
                                        height: 120,
                                        fit: BoxFit.cover,
                                      ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: GestureDetector(
                                onTap: () => _removeImage(index),
                                child: const CircleAvatar(
                                  radius: 12,
                                  backgroundColor: Colors.black54,
                                  child: HugeIcon(
                                    icon: HugeIcons.strokeRoundedCancel01,
                                    color: Colors.white,
                                    size: 16,
                                    strokeWidth: 1.8,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),

      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: const BoxDecoration(
            color: kNeuSurface,
            border: Border(top: BorderSide(color: kNeuShadow)),
          ),
          child: Row(
            children: [
              TextButton.icon(
                onPressed:
                    _pickedImages.length < _maxImages && !_isUploadingImage
                    ? _pickImage
                    : null,
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedImageAdd02,
                  strokeWidth: 1.8,
                  color: Color(0xFF00003C),
                  size: 24,
                ),
                label: Text(
                  'Photo',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF00003C),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed:
                    _pickedImages.length < _maxImages && !_isUploadingImage
                    ? _pickVideo
                    : null,
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedVideoReplay,
                  strokeWidth: 1.8,
                  color: Color(0xFF00003C),
                  size: 24,
                ),
                label: Text(
                  'Video',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF00003C),
                  ),
                ),
              ),
              if (_isUploadingImage) ...[
                const SizedBox(width: 4),
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
              const Spacer(),
              Text(
                '${_pickedImages.length}/$_maxImages',
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
