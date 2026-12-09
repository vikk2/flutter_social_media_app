import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('heart-outline.svg fills by swapping one attribute', () async {
    const asset = 'assets/icons/heart-outline.svg';
    final outline = await rootBundle.loadString(asset);

    // the swap the widget performs
    expect(outline.contains('fill="none"'), isTrue);
    final filled = outline.replaceFirst('fill="none"', 'fill="currentColor"');
    expect(filled.contains('fill="none"'), isFalse);
    expect(filled.contains('fill="currentColor"'), isTrue);

    // both variants must actually parse as renderable SVG
    await vg.loadPicture(SvgStringLoader(outline), null);
    await vg.loadPicture(SvgStringLoader(filled), null);
  });
}
