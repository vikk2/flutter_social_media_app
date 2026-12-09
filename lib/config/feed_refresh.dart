import 'package:flutter/foundation.dart';

/// A nudge asking the feed to reload, mirroring the web's useFeedRefresh.
///
/// The nav bar lives in the shell and the feed is a tab inside it, so the tap
/// has nowhere to travel down to — a counter something else can watch is the
/// shortest path between them. The VALUE is meaningless; only the change is.
class FeedRefresh {
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static void request() => tick.value++;
}
