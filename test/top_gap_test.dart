import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaifinn_mobile/config/spacing.dart';
import 'package:kaifinn_mobile/screens/articles/articles_screen.dart';
import 'package:kaifinn_mobile/screens/music/music_screen.dart';

void main() {
  // Feed and Courses hit the network on load, so they can't be pumped here.
  // Articles and Music read bundled fixtures and render for real.
  testWidgets('tab screens share the same gap under the app bar', (tester) async {
    Future<double> gapFor(Widget screen) async {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pumpAndSettle();

      final appBar = tester.getRect(find.byType(AppBar));
      final firstItem = tester.getRect(find.byType(ListView).first);
      // ListView spans the viewport; its first child is what the gap applies to
      final content = tester.getRect(
        find.descendant(of: find.byType(ListView).first, matching: find.byType(Padding)).first,
      );
      expect(firstItem.top, appBar.bottom);
      return content.top - appBar.bottom;
    }

    expect(await gapFor(const ArticlesScreen()), kScreenTopGap);
    expect(await gapFor(const MusicScreen()), kScreenTopGap);
  });
}
