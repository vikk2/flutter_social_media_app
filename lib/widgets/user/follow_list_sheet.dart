import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';
import 'package:kaifinn_mobile/models/user.dart';
import 'package:kaifinn_mobile/screens/posts/discussion_sheet.dart'
    show neuConfirmDialog;
import 'package:kaifinn_mobile/screens/profile/profile_screen.dart';
import 'package:kaifinn_mobile/services/follow_service.dart';
import 'package:kaifinn_mobile/widgets/user/avatar_image.dart';
import 'package:kaifinn_mobile/widgets/common/neu_snack.dart';
import 'package:kaifinn_mobile/widgets/common/neu_tabs.dart';
import 'package:kaifinn_mobile/widgets/user/user_avatar.dart';

const Color _kBrandBlue = Color(0xFF00003C);

enum FollowListKind {
  followers('Followers', 'No followers yet'),
  following('Following', 'Not following anyone yet');

  final String title;
  final String emptyMessage;

  const FollowListKind(this.title, this.emptyMessage);
}

class FollowListSheet extends StatefulWidget {
  final int userId;

  final FollowListKind kind;

  final bool isSelf;

  const FollowListSheet({
    required this.userId,
    required this.kind,
    this.isSelf = false,
    super.key,
  });

  static Future<bool> show(
    BuildContext context, {
    required int userId,
    required FollowListKind kind,
    bool isSelf = false,
  }) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kNeuSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) =>
          FollowListSheet(userId: userId, kind: kind, isSelf: isSelf),
    );
    return changed ?? false;
  }

  @override
  State<FollowListSheet> createState() => _FollowListSheetState();
}

class _FollowListSheetState extends State<FollowListSheet> {
  late FollowListKind _active = widget.kind;

  final Map<FollowListKind, List<User>> _lists = {};

  final Set<FollowListKind> _failed = {};

  final Set<int> _followingIds = {};

  final Set<int> _busy = {};

  bool _changed = false;

  int? _myId;

  @override
  void initState() {
    super.initState();
    _load(_active);
    if (widget.isSelf && _active != FollowListKind.following) {
      _load(FollowListKind.following);
    }
    _loadMyId();
  }

  Future<void> _loadMyId() async {
    try {
      final me = await UserAvatar.currentUser();
      if (!mounted) return;
      setState(() {
        _myId = me.id;
        // Whichever list landed first was ordered without knowing who you are,
        // and you belong at the top of it.
        if (!widget.isSelf) {
          for (final kind in _lists.keys.toList()) {
            _lists[kind] = _ordered(_lists[kind]!);
          }
        }
      });
    } catch (_) {}
  }

  /// You first, then the people you already follow, then everyone else in the
  /// order the API gave them. Ordered once per load rather than reactively, so
  /// a row never jumps out from under you when you follow someone.
  List<User> _ordered(List<User> users) {
    int rank(User user) {
      if (user.id == _myId) return 2;
      return _isFollowing(user) ? 1 : 0;
    }

    return List<User>.from(users)..sort((a, b) => rank(b).compareTo(rank(a)));
  }

  Future<void> _load(FollowListKind kind) async {
    try {
      final result = kind == FollowListKind.followers
          ? await FollowService().getFollowers(widget.userId)
          : await FollowService().getFollowing(widget.userId);
      if (!mounted) return;

      final ordered = widget.isSelf ? result : _ordered(result);

      setState(() {
        _lists[kind] = ordered;
        if (kind == FollowListKind.following && widget.isSelf) {
          _followingIds
            ..clear()
            ..addAll(ordered.map((u) => u.id));
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lists[kind] = [];
        _failed.add(kind);
      });
    }
  }

  void _select(FollowListKind kind) {
    if (kind == _active) return;
    setState(() => _active = kind);
    if (!_lists.containsKey(kind)) _load(kind);
  }

  bool _canManage(User user) => user.id != _myId;

  bool _isFollowing(User user) {
    final stored = FollowStore.get(user.id);
    if (stored != null) return stored;
    if (widget.isSelf && _followingIds.contains(user.id)) return true;
    return user.isFollowing ?? false;
  }

  void _message(User user) {
    showNeuSnack(context, 'Messaging is not available yet');
  }

  Future<void> _followBack(User user) async {
    if (_busy.contains(user.id)) return;
    setState(() {
      _busy.add(user.id);
      _followingIds.add(user.id);
    });
    FollowStore.set(user.id, true);

    try {
      final following = await FollowService().toggleFollow(user.id);
      if (!mounted) return;
      FollowStore.set(user.id, following);
      setState(() {
        if (following) {
          _followingIds.add(user.id);
          if (widget.isSelf) _lists[FollowListKind.following]?.insert(0, user);
        } else {
          _followingIds.remove(user.id);
        }
        _changed = true;
      });
    } catch (e) {
      if (!mounted) return;
      FollowStore.set(user.id, false);
      setState(() => _followingIds.remove(user.id));
      showNeuSnack(context, 'Failed to follow', tone: NeuSnackTone.error);
    } finally {
      if (mounted) setState(() => _busy.remove(user.id));
    }
  }

  Future<void> _unfollow(User user) async {
    if (_busy.contains(user.id)) return;

    final confirmed = await neuConfirmDialog(
      context,
      icon: HugeIcons.strokeRoundedUserRemove01,
      title: 'Unfollow ${user.username}?',
      message: 'Their posts will stop showing up in your feed.',
      confirmLabel: 'Unfollow',
    );
    if (confirmed != true || !mounted) return;

    final following = widget.isSelf ? _lists[FollowListKind.following] : null;
    final index = following?.indexOf(user) ?? -1;

    setState(() {
      _busy.add(user.id);
      _followingIds.remove(user.id);
      if (index >= 0) following!.removeAt(index);
      _changed = true;
    });
    FollowStore.set(user.id, false);

    try {
      final stillFollowing = await FollowService().toggleFollow(user.id);
      if (!mounted) return;
      FollowStore.set(user.id, stillFollowing);
      if (stillFollowing) {
        setState(() {
          _followingIds.add(user.id);
          if (index >= 0) following!.insert(index, user);
        });
        showNeuSnack(context, 'Failed to unfollow', tone: NeuSnackTone.error);
      } else {
        // Your own list drops the row on success, so without this the person
        // just vanishes with nothing said.
        showNeuSnack(context, 'Unfollowed ${user.username}');
      }
    } catch (e) {
      if (!mounted) return;
      FollowStore.set(user.id, true);
      setState(() {
        _followingIds.add(user.id);
        if (index >= 0) following!.insert(index, user);
      });
      showNeuSnack(context, 'Failed to unfollow', tone: NeuSnackTone.error);
    } finally {
      if (mounted) setState(() => _busy.remove(user.id));
    }
  }

  void _openProfile(User user) {
    Navigator.pop(context, _changed);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ProfileScreen(userId: user.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          _tabBar(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: NeuTabBar(
        labels: [for (final kind in FollowListKind.values) kind.title],
        selectedIndex: FollowListKind.values.indexOf(_active),
        onSelected: (index) => _select(FollowListKind.values[index]),
      ),
    );
  }

  Widget _body() {
    final list = _lists[_active];
    if (list == null) {
      return const Center(child: CircularProgressIndicator(color: _kBrandBlue));
    }
    if (list.isEmpty) {
      return Align(
        alignment: const Alignment(0, -0.4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/userGlass.png',
              width: 180,
              cacheWidth: 540,
            ),
            const SizedBox(height: 8),
            Text(
              _failed.contains(_active)
                  ? 'Could not load this list'
                  : _active.emptyMessage,
              style: GoogleFonts.poppins(fontSize: 14, color: kTextMuted),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      top: false,
      child: ListView.builder(
        key: ValueKey(_active),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: list.length,
        itemBuilder: (context, index) => _row(list[index]),
      ),
    );
  }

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
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      // Your own row carries no buttons, so without this it
                      // reads as just another person in the list.
                      if (user.id == _myId) ...[
                        const SizedBox(width: 8),
                        _youChip(),
                      ],
                    ],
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
            if (_canManage(user)) ...[
              const SizedBox(width: 8),
              ..._rowActions(user),
            ],
          ],
        ),
      ),
    );
  }

  // button action
  Widget _youChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: kNeuSurface,
        borderRadius: BorderRadius.circular(10),
        boxShadow: neuExtruded(distance: 2, blur: 4),
      ),
      child: Text(
        'You',
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: _kBrandBlue,
        ),
      ),
    );
  }

  // button action
  List<Widget> _rowActions(User user) {
    final busy = _busy.contains(user.id);

    final following = _isFollowing(user);

    if (!widget.isSelf) {
      return [
        _RowButton(
          label: following ? 'Following' : 'Follow',
          subdued: following,
          onTap: busy
              ? null
              : () => following ? _unfollow(user) : _followBack(user),
        ),
      ];
    }

    if (!following) {
      return [
        _RowButton(
          label: 'Follow back',
          onTap: busy ? null : () => _followBack(user),
        ),
      ];
    }

    return [
      if (widget.isSelf) ...[
        _RowButton(
          icon: HugeIcons.strokeRoundedMessage01,
          label: 'Message',
          onTap: busy ? null : () => _message(user),
        ),
        const SizedBox(width: 8),
      ],
      _RowButton(
        icon: HugeIcons.strokeRoundedUserMinus01,
        label: 'Unfollow',
        subdued: true,
        onTap: busy ? null : () => _unfollow(user),
      ),
    ];
  }
}

class _RowButton extends StatefulWidget {
  final List<List<dynamic>>? icon;
  final String label;
  final bool subdued;
  final VoidCallback? onTap;

  const _RowButton({
    this.icon,
    required this.label,
    required this.onTap,
    this.subdued = false,
  });

  @override
  State<_RowButton> createState() => _RowButtonState();
}

class _RowButtonState extends State<_RowButton> {
  static const double _size = 40;
  static const Color _brandLight = Color(0xFF26264F);
  static const Color _brandDark = Color(0xFF00002A);

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final down = _pressed && enabled;

    final iconData = widget.icon;
    final Color foreground = widget.subdued ? kTextMuted : Colors.white;

    final Widget content = iconData == null
        ? Text(
            widget.label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          )
        : HugeIcon(
            icon: iconData,
            size: 19,
            color: foreground,
            strokeWidth: 1.9,
          );

    final BoxConstraints shapeConstraints = iconData == null
        ? const BoxConstraints(minWidth: 96, minHeight: _size)
        : const BoxConstraints.tightFor(width: _size, height: _size);

    final BoxShape shape = iconData == null
        ? BoxShape.rectangle
        : BoxShape.circle;

    final BorderRadius? radius = iconData == null
        ? BorderRadius.circular(_size / 2)
        : null;

    final Widget face = widget.subdued && down
        ? NeuInset(
            radius: _size / 2,
            depth: 6,
            padding: EdgeInsets.zero,
            child: ConstrainedBox(
              constraints: shapeConstraints,
              child: Center(child: content),
            ),
          )
        : Container(
            constraints: shapeConstraints,
            padding: iconData == null
                ? const EdgeInsets.symmetric(horizontal: 16)
                : EdgeInsets.zero,
            decoration: BoxDecoration(
              shape: shape,
              borderRadius: radius,
              color: widget.subdued ? kNeuSurface : null,
              gradient: widget.subdued
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: down
                          ? const [_brandDark, _brandLight]
                          : const [_brandLight, _brandDark],
                    ),
              boxShadow: down
                  ? const [
                      BoxShadow(
                        color: kNeuShadowDeep,
                        offset: Offset(1, 1),
                        blurRadius: 3,
                      ),
                    ]
                  : neuExtruded(distance: 3, blur: 7),
            ),
            child: Center(widthFactor: 1, child: content),
          );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: GestureDetector(
          onTap: widget.onTap,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            offset: Offset(0, down ? 0.04 : 0),
            child: face,
          ),
        ),
      ),
    );
  }
}
