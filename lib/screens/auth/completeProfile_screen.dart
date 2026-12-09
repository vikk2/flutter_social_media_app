import 'package:flutter/material.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/media.dart';
import 'package:kaifinn_mobile/screens/home/home_screen.dart';
import '../../services/user_service.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/upload_service.dart';
import '../../widgets/user/avatar_image.dart';
import '../../widgets/user/user_avatar.dart';
import 'dart:io';

class CompleteprofileScreen extends StatefulWidget {
  const CompleteprofileScreen({super.key});

  @override
  State<CompleteprofileScreen> createState() => _CompleteprofileScreenState();
}

class _CompleteprofileScreenState extends State<CompleteprofileScreen> {
  final _bioController = TextEditingController();
  File? _pickedImage;
  String? _uploadAvatarUrl;
  bool _isLoading = false;
  bool _isUploadingImage = false;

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
        _uploadAvatarUrl = url;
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
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      await UserService().updateProfile(
        bio: _bioController.text.isEmpty ? null : _bioController.text,
        avatarUrl: _uploadAvatarUrl,
      );
      _goToHome();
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

  void _goToHome() {
    // The signup that led here may have left another account cached.
    UserAvatar.invalidate();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const HomeScreen()),
      (route) => false,
    );
  }

  Widget _labeledField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    int? maxLength,
    String? hintText,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 241, 241, 241),
        borderRadius: BorderRadius.circular(20),
      ),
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
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: 20),
              GestureDetector(
                onTap: _isUploadingImage ? null : _pickImage,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 45,
                      backgroundColor: const Color.fromARGB(255, 241, 241, 241),
                      backgroundImage: kDefaultAvatar,
                      foregroundImage: _pickedImage != null
                          ? FileImage(_pickedImage!)
                          : null,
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
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFF00003C),
                        child: const Icon(
                          Icons.camera_alt_outlined,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20),

              Text(
                'Complete Your Profile',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 5),

              Text(
                'Introduce yourself to others in Kaifinn',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color.fromARGB(255, 99, 99, 99),
                ),
              ),
              SizedBox(height: 50),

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
              SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 45,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00003C),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          )
                        : Text(
                            'Save Profile',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),

              TextButton(
                onPressed: _isLoading ? null : _goToHome,
                child: Text(
                  'Skip for now',
                  style: GoogleFonts.poppins(color: Colors.blueGrey),
                ),
              ),
              SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
