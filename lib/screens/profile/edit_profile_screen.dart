import 'dart:io';
import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kaifinn_mobile/config/media.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/services/user_service.dart';
import 'package:kaifinn_mobile/services/upload_service.dart';
import 'package:kaifinn_mobile/widgets/common/neu_form.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  final User user;

  const EditProfileScreen({required this.user, super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;
  File? _pickedImage;
  String? _avatarUrl;
  bool _isLoading = false;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(
      text: widget.user.firstName ?? '',
    );
    _lastNameController = TextEditingController(
      text: widget.user.lastName ?? '',
    );
    _usernameController = TextEditingController(text: widget.user.username);
    _bioController = TextEditingController(text: widget.user.bio ?? '');
    _avatarUrl = widget.user.avatarUrl;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (pickedFile == null) return;

    // Refused here rather than at the end of an upload the server will reject.
    final picked = File(pickedFile.path);
    if (await picked.length() > kMaxImageBytes) {
      if (!mounted) return;
      showNeuSnack(
        context,
        'Images must be under ${kMaxImageMb}MB',
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
      return;
    }

    setState(() {
      _pickedImage = picked;
      _isUploadingImage = true;
    });

    try {
      final url = await UploadService().uploadAvatar(_pickedImage!);
      setState(() {
        _avatarUrl = url;
      });
    } catch (e) {
      if (mounted) {
        showNeuSnack(
          context,
          'Failed to upload image',
          tone: NeuSnackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Future<void> _saveProfile() async {
    final newUsername = _usernameController.text.trim();
    if (newUsername.isEmpty) {
      showNeuSnack(
        context,
        'Username cannot be empty',
        tone: NeuSnackTone.error,
      );
      return;
    }

    // Past the guard, so the edit is going through — the keyboard has nothing
    // left to do and would only cover the result.
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    final newFirstName = _firstNameController.text.trim();
    final newLastName = _lastNameController.text.trim();

    try {
      await UserService().updateProfile(
        // Sent only when changed, so an untouched field keeps whatever the row
        // already holds. Emptying one sends '' — the only way to clear a name,
        // since a missing field is COALESCEd back to the stored value.
        firstName: newFirstName == (widget.user.firstName ?? '')
            ? null
            : newFirstName,
        lastName: newLastName == (widget.user.lastName ?? '')
            ? null
            : newLastName,
        // Only send username if it actually changed.
        username: newUsername == widget.user.username ? null : newUsername,
        bio: _bioController.text.isEmpty ? null : _bioController.text,
        avatarUrl: _avatarUrl,
      );
      // Refresh the cached avatar shown in app bars.
      UserAvatar.invalidate();
      if (!mounted) return;
      // Root-overlay card, so it outlives the pop and is read on the profile
      // this just changed.
      showNeuSnack(context, 'Profile updated');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showNeuSnack(
        context,
        e.toString().replaceAll('Exception: ', ''),
        tone: NeuSnackTone.error,
        aboveNav: false,
      );
      setState(() => _isLoading = false);
    }
  }

  ImageProvider? _avatarImage() {
    if (_pickedImage != null) return FileImage(_pickedImage!);
    if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
      return NetworkImage(_avatarUrl!);
    }
    return null;
  }

  Widget _labeledField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    int? maxLength,
    String? hintText,
  }) {
    // Carved rather than filled: the groove is the input, which is the same
    // shape [NeuField] gives the auth forms. This one keeps its own label and
    // counter, so it builds the well directly instead of reusing that widget.
    return NeuInset(
      radius: 20,
      depth: 6,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.blueGrey,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            maxLines: maxLines,
            maxLength: maxLength,
            buildCounter:
                (
                  context, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => maxLength == null
                ? null
                : Text(
                    '$currentLength/$maxLength',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.blueGrey.shade300,
                    ),
                  ),
            style: GoogleFonts.poppins(fontSize: 15),
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: hintText,
              hintStyle: GoogleFonts.poppins(
                fontSize: 15,
                color: Colors.blueGrey.shade200,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatarImage = _avatarImage();
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.black,
        leading: IconButton(
          icon: const HugeIcon(
            icon: HugeIcons.strokeRoundedArrowLeft01,
            size: 24,
            color: Colors.black87,
            strokeWidth: 2,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Edit Profile',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _isUploadingImage ? null : _pickImage,
                child: Stack(
                  children: [
                    // Standing proud of the page, so the one thing you tap up
                    // here reads as raised rather than printed on it.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: neuExtruded(distance: 6, blur: 14),
                      ),
                      child: CircleAvatar(
                        radius: 45,
                        backgroundColor: kNeuSurface,
                        // picked file, else the saved avatar, else the default
                        backgroundImage: kDefaultAvatar,
                        foregroundImage: avatarImage,
                        onForegroundImageError: avatarImage == null
                            ? null
                            : (error, stackTrace) {},
                      ),
                    ),
                    if (_isUploadingImage)
                      Positioned.fill(
                        child: CircleAvatar(
                          radius: 45,
                          backgroundColor: Colors.black38,
                          child: const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      // A small seat under the badge so it sits on the avatar
                      // rather than being cut out of it.
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: kNeuShadowDeep,
                              offset: Offset(2, 2),
                              blurRadius: 5,
                            ),
                          ],
                        ),
                        child: const CircleAvatar(
                          radius: 16,
                          backgroundColor: Color(0xFF00003C),
                          child: Icon(
                            Icons.camera_alt_outlined,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Half the row each: the two names read as one line, and
                    // neither is long enough to want the full width.
                    Expanded(
                      child: _labeledField(
                        label: 'First name',
                        controller: _firstNameController,
                        maxLength: 70,
                        hintText: 'First name',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _labeledField(
                        label: 'Last name',
                        controller: _lastNameController,
                        maxLength: 70,
                        hintText: 'Last name',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: _labeledField(
                  label: 'Username',
                  controller: _usernameController,
                  maxLength: 30,
                  hintText: 'Your username',
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: _labeledField(
                  label: 'Bio',
                  controller: _bioController,
                  maxLines: 2,
                  maxLength: 150,
                  hintText: 'Tell others about yourself...',
                ),
              ),
              const SizedBox(height: 28),
              // The same raised action the auth screens use, so "save" behaves
              // and presses identically wherever you meet it.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: NeuSubmitButton(
                  label: 'Save Changes',
                  loading: _isLoading,
                  onTap: _saveProfile,
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
