import 'package:flutter/widgets.dart';

/// Gap between the app bar and the first item of a screen's content.
///
/// Every tab screen uses this so the tabs line up when you switch between them.
const double kScreenTopGap = 10.0;

/// Height of the bottom nav bar in HomeScreen.
const double kBottomNavHeight = 64.0;

/// Bottom padding a tab screen's scroll view needs.
///
/// HomeScreen sets `extendBody: true`, so the nav bar is painted *over* the
/// body — without this the last item scrolls underneath it and never becomes
/// fully visible. viewPadding (not padding) because the home indicator inset
/// still applies even after the nav bar has consumed it.
double bottomContentGap(BuildContext context) =>
    kBottomNavHeight + MediaQuery.viewPaddingOf(context).bottom + 16;
