import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaifinn_mobile/screens/music/music_screen.dart';

void main() {
  Future<void> openTrending(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: MusicScreen()));
    await tester.pumpAndSettle();
    // the rail is below the fold; ListView builds lazily
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
  }

  testWidgets('trending songs are 4 per column', (tester) async {
    await openTrending(tester);

    for (final title in ['SONMALAI', 'Sucka Free', 'Angel']) {
      expect(find.text(title), findsOneWidget, reason: '\$title should be on screen');
    }

    final a = tester.getRect(find.text('SONMALAI'));
    final b = tester.getRect(find.text('Sucka Free'));
    expect(b.top, greaterThan(a.top), reason: 'second song sits below the first');
    expect((b.left - a.left).abs() < 1, isTrue, reason: 'same column, same x');
  });

  testWidgets('columns snap into place instead of resting part-way', (tester) async {
    await openTrending(tester);

    final pageView = find.descendant(
      of: find.byType(MusicScreen),
      matching: find.byType(PageView),
    ).last;

    final startX = tester.getRect(find.text('SONMALAI')).left;

    // a short nudge should fall back to where it started
    await tester.drag(pageView, const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(find.text('SONMALAI'), findsOneWidget);
    expect(tester.getRect(find.text('SONMALAI')).left, startX,
        reason: 'a half-hearted swipe settles back on the same column');

    // a real swipe advances exactly one column
    await tester.fling(pageView, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('SONMALAI'), findsNothing, reason: 'column 1 scrolled away');
    expect(find.text('Thought I was dead'), findsOneWidget,
        reason: 'column 2 is now showing');
    expect(tester.getRect(find.text('យល់ច្រឡំ Confus')).left, startX,
        reason: 'column 2 lands exactly where column 1 sat');
  });
}
