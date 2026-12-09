import 'package:flutter/foundation.dart';

/// The unread count, shared so the bell can wear a badge without owning the
/// list that produces it.
///
/// Same pattern as FollowStore: the badge sits in the feed's app bar, the
/// number changes on the notifications screen, and neither should have to know
/// about the other.
class NotificationStore {
  static final ValueNotifier<int> unread = ValueNotifier<int>(0);

  static void set(int value) => unread.value = value < 0 ? 0 : value;

  /// One fewer, floored at zero — for a single row being read.
  static void decrement() => set(unread.value - 1);

  static void clear() => set(0);
}
