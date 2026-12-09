import 'package:flutter_test/flutter_test.dart';
import 'package:kaifinn_mobile/services/articles_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled article fixtures parse', () async {
    final articles = await ArticlesService().getArticles();

    expect(articles.length, 20);
    expect(articles.every((a) => a.title.isNotEmpty), isTrue);
    expect(articles.every((a) => a.authorUsername.isNotEmpty), isTrue);
    expect(articles.fold<int>(0, (n, a) => n + a.comments.length), 9);

    final byId = await ArticlesService().getArticleById(3);
    expect(byId?.title, 'Designing a Minimal Social Feed');
    expect(byId?.thumbnailUrl, 'assets/images/articles/article3.jpg');
  });
}
