import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/screens/auth/welcome_screen.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart'
    show neuConfirmDialog;
import 'package:kaifinn_mobile/screens/profile/edit_profile_screen.dart';
import 'package:kaifinn_mobile/services/auth_services.dart';
import 'package:kaifinn_mobile/services/course_services.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/services/share_service.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const Color _kBrandBlue = Color(0xFF00003C);

// One colour per row, so a setting can be found by the shape and colour of its
// badge before the label has been read. Muted rather than saturated: eight
// bright chips down one page would read as a toybox, and the surface they sit
// in is a pale grey.
const Color _kIconProfile = _kBrandBlue;
const Color _kIconPassword = Color(0xFF6B4EFF); // violet
const Color _kIconPush = Color(0xFFE08A00); // amber
const Color _kIconEmail = Color(0xFF0E8F8F); // teal
const Color _kIconPrivacy = Color(0xFF2E7D32); // green
const Color _kIconBlocked = Color(0xFF8D6E63); // brown
const Color _kIconHelp = Color(0xFF0277BD); // light blue
const Color _kIconTerms = Color(0xFF5C6BC0); // indigo
const Color _kIconDanger = Color(0xFFD32F2F); // red

class SettingsScreen extends StatefulWidget {
  final User user;

  const SettingsScreen({required this.user, super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late User _user = widget.user;

  bool _changed = false;

  Future<void> _openEditProfile() async {
    final updated = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => EditProfileScreen(user: _user)),
    );
    if (updated != true || !mounted) return;

    UserAvatar.invalidate();
    _changed = true;
    // The row above the list shows the avatar and name that were just edited,
    // so it has to hear about it too.
    try {
      final me = await UserAvatar.currentUser();
      if (mounted) setState(() => _user = me);
    } catch (_) {}
  }

  /// A row that is on the page for the shape of the page, with nothing behind
  /// it yet. It says so rather than doing nothing — a control that swallows a
  /// tap in silence reads as broken, which is worse than not being ready.
  void _soon(String what) {
    // The app's own card rather than a Material snackbar: this page is
    // kNeuSurface end to end, and a flat dark slab sliding up over it belongs
    // to a different app. Info, not error — nothing went wrong.
    showNeuSnack(
      context,
      '$what is not available yet',
      tone: NeuSnackTone.info,
      aboveNav: false,
    );
  }

  Future<void> _logout() async {
    final confirmed = await neuConfirmDialog(
      context,
      icon: HugeIcons.strokeRoundedLogoutSquare02,
      title: 'Log out?',
      message: 'You will need to sign in again to get back to your account.',
      confirmLabel: 'Log out',
    );
    if (confirmed != true || !mounted) return;

    await AuthService().logout();
    // Everything cached about who you are goes with the token — the next
    // person to sign in on this phone must not inherit any of it.
    UserAvatar.invalidate();
    FollowStore.clear();
    ShareStore.clear();
    SavedCourseStore.clear();
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        backgroundColor: kNeuSurface,
        appBar: AppBar(
          backgroundColor: kNeuSurface,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.pop(context, _changed),
            icon: const HugeIcon(
              icon: HugeIcons.strokeRoundedArrowLeft01,
              strokeWidth: 1.8,
              color: Colors.black87,
            ),
            tooltip: 'Back',
          ),
          title: Text(
            'Settings',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _identity(),
            const SizedBox(height: 28),
            _sectionTitle('Account'),
            const SizedBox(height: 10),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedUserEdit01,
              iconColor: _kIconProfile,
              label: 'Edit profile',
              onTap: _openEditProfile,
            ),
            const SizedBox(height: 12),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedLockPassword,
              iconColor: _kIconPassword,
              label: 'Password',
              onTap: () => _soon('Changing your password'),
              soon: true,
            ),
            const SizedBox(height: 28),

            _sectionTitle('Notifications'),
            const SizedBox(height: 10),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedNotification01,
              iconColor: _kIconPush,
              label: 'Push notifications',
              onTap: () => _soon('Notification settings'),
              soon: true,
            ),
            const SizedBox(height: 12),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedMail01,
              iconColor: _kIconEmail,
              label: 'Email notifications',
              onTap: () => _soon('Email settings'),
              soon: true,
            ),
            const SizedBox(height: 28),

            _sectionTitle('Privacy'),
            const SizedBox(height: 10),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedSquareLock02,
              iconColor: _kIconPrivacy,
              label: 'Private account',
              onTap: () => _soon('Private accounts'),
              soon: true,
            ),
            const SizedBox(height: 12),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedUserBlock01,
              iconColor: _kIconBlocked,
              label: 'Blocked accounts',
              onTap: () => _soon('Blocking'),
              soon: true,
            ),
            const SizedBox(height: 28),

            _sectionTitle('About'),
            const SizedBox(height: 10),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedHelpCircle,
              iconColor: _kIconHelp,
              label: 'Help',
              onTap: () => _soon('The help centre'),
              soon: true,
            ),
            const SizedBox(height: 12),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedFileValidation,
              iconColor: _kIconTerms,
              label: 'Terms and privacy',
              onTap: () => _soon('Terms and privacy'),
              soon: true,
            ),
            const SizedBox(height: 28),

            _sectionTitle('Session'),
            const SizedBox(height: 10),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedLogoutSquare02,
              iconColor: _kIconDanger,
              label: 'Log out',
              danger: true,
              onTap: _logout,
            ),
            const SizedBox(height: 12),
            _SettingsRow(
              icon: HugeIcons.strokeRoundedDelete02,
              iconColor: _kIconDanger,
              label: 'Delete account',
              danger: true,
              onTap: () => _soon('Deleting your account'),
              soon: true,
            ),
          ],
        ),
      ),
    );
  }

  /// Who you are signed in as. Worth stating on the page that can sign you
  /// out — on a shared phone it is the question the button raises.
  Widget _identity() {
    final fullName = _user.fullName;

    return Row(
      children: [
        AvatarImage(url: _user.avatarUrl, radius: 28),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _user.username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              if (fullName != null)
                Text(
                  fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 13, color: kTextMuted),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String label) {
    return Text(
      label.toUpperCase(),
      style: GoogleFonts.poppins(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: kTextFaint,
      ),
    );
  }
}

/// One setting, standing proud of the surface on its own.
///
/// A row rather than a slab of them: each action is separately tappable, so
/// each gets its own relief and its own press. Pressed, it sinks into the
/// surface as a groove — the same movement the profile's pill makes, which is
/// what makes the tap feel like a button rather than a repaint.
class _SettingsRow extends StatefulWidget {
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  /// The colour of the glyph in its well. One per row, so a setting can be
  /// picked out by colour before its label has been read.
  final Color iconColor;

  /// Something you can't take back, which puts the label in red as well as the
  /// icon. The colour is the warning, so it is spent on those rows alone.
  final bool danger;

  /// Nothing behind this one yet. It keeps its place in the list — the shape of
  /// the page is the point — but it is drawn back from the ones that work, and
  /// carries a chip saying so, rather than looking live and failing quietly.
  final bool soon;

  const _SettingsRow({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.iconColor,
    this.danger = false,
    this.soon = false,
  });

  @override
  State<_SettingsRow> createState() => _SettingsRowState();
}

class _SettingsRowState extends State<_SettingsRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    const radius = 20.0;
    const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 14);

    // Drawn back rather than greyed out: the row is still legible and still
    // answers a tap, it just doesn't compete with the ones that work. The icon
    // keeps its colour either way — it is what the row is found by, and a page
    // of grey badges would be a page you have to read end to end.
    final soon = widget.soon;
    final labelColor = widget.danger ? _kIconDanger : Colors.black87;

    final body = Row(
      children: [
        // The glyph sits in a well of its own: carved against a raised row, so
        // the two readings of the surface sit side by side rather than the
        // icon floating on the panel.
        NeuInset(
          radius: 14,
          depth: 4,
          padding: const EdgeInsets.all(10),
          child: HugeIcon(
            icon: widget.icon,
            strokeWidth: 1.8,
            size: 20,
            color: widget.iconColor,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: soon ? kTextMuted : labelColor,
            ),
          ),
        ),
        if (soon) ...[const SizedBox(width: 8), const _SoonChip()],
        const SizedBox(width: 8),
        const Icon(Icons.chevron_right, size: 20, color: kTextFaint),
      ],
    );

    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: _pressed
          ? NeuInset(radius: radius, depth: 6, padding: padding, child: body)
          : Container(
              padding: padding,
              decoration: BoxDecoration(
                color: kNeuSurface,
                borderRadius: BorderRadius.circular(radius),
                boxShadow: neuExtruded(distance: 4, blur: 10),
              ),
              child: body,
            ),
    );
  }
}

/// The badge on a row that isn't wired up yet. Carved rather than raised — it
/// is a label on the row, not a second thing to press.
class _SoonChip extends StatelessWidget {
  const _SoonChip();

  @override
  Widget build(BuildContext context) {
    return NeuInset(
      radius: 8,
      depth: 3,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        'Soon',
        style: GoogleFonts.poppins(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: kTextFaint,
        ),
      ),
    );
  }
}
