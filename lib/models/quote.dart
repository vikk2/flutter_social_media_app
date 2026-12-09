/// A quotation on the Quotes tab.
///
/// Static, deliberately: there is no tbl_quotes and no /quotes endpoint yet,
/// so this list is the whole feature's data. It mirrors the web's
/// `useQuotes.ts` — same quotes, same topics, same order — so the two tabs show
/// the same wall until there is a server to ask.
class Quote {
  final int id;
  final String text;
  final String author;

  /// Where it came from — a book, a talk, a paper. Null when unknown.
  final String? source;

  /// Groups the wall; the filter row is built from whatever appears here.
  final String topic;

  const Quote({
    required this.id,
    required this.text,
    required this.author,
    required this.topic,
    this.source,
  });

  /// What lands on the clipboard: the words, then who said them. Matches how
  /// you would paste one into a message yourself.
  String get shareText => '“$text” — $author';
}

const List<Quote> kQuotes = [
  Quote(
    id: 1,
    text: 'គ្នាច្រើន អន្សមខ្លោច គ្នាដូចស្រមោចអន្សមឆៅ',
    author: 'Visal Sang',
    source: 'Internet',
    topic: 'សុភាសិតខ្មែរ',
  ), 
  Quote(
    id: 2,
    text:
        'កុំតូចចិត្តក្នុងការសម្រេចចិត្តធ្វើអ្វីមួយ ដោយសារតែអ្នកមិនទាន់មានជំនាញ',
    author: 'ឌីម៉ង់',
    source: 'Internet',
    topic: 'សុភាសិតខ្មែរ',
  ),
  Quote(
    id: 3,
    text: 'កុំស្អប់អ្នកប្រាជ្ញ នាំខ្លួនឯងខ្លៅ ប្រាជ្ញស្ដីប្រដៅចង់អោយចេះ',
    author: 'Sambath',
    source: 'Facebook',
    topic: 'សុភាសិតខ្មែរ',
  ),
  Quote(
    id: 4,
    text:
        'ស្នេហាតារា ត្រូវចិត្តគេបើសិនកាន់ផ្កាស្លា ត្រូវម៉ាត់គេបើសិនបែកស្នេហា',
    author: 'Vannda',
    topic: 'Love',
  ),
  Quote(
    id: 5,
    text:
        'Perfection is achieved not when there is nothing more to add, but when there is nothing left to take away.',
    author: 'Antoine de Saint-Exupéry',
    source: 'Terre des Hommes',
    topic: 'Design',
  ),
  Quote(
    id: 6,
    text: 'The details are not the details. They make the design.',
    author: 'Charles Eames',
    topic: 'Design',
  ),
  Quote(
    id: 7,
    text: 'It does not matter how slowly you go as long as you do not stop.',
    author: 'Confucius',
    topic: 'Persistence',
  ),
  Quote(
    id: 8,
    text: 'The best way out is always through.',
    author: 'Robert Frost',
    source: 'A Servant to Servants',
    topic: 'Persistence',
  ),
  Quote(
    id: 9,
    text: 'Fall seven times, stand up eight.',
    author: 'Japanese proverb',
    topic: 'Persistence',
  ),
  Quote(
    id: 10,
    text: 'The expert in anything was once a beginner.',
    author: 'Helen Hayes',
    topic: 'Learning',
  ),
  Quote(
    id: 11,
    text: 'Anyone who has never made a mistake has never tried anything new.',
    author: 'Albert Einstein',
    topic: 'Learning',
  ),
  Quote(
    id: 12,
    text:
        'Tell me and I forget. Teach me and I remember. Involve me and I learn.',
    author: 'Benjamin Franklin',
    topic: 'Learning',
  ),
];

/// Every topic present, in the order it first appears — so adding a quote adds
/// its topic to the filter row without a second list to keep in step.
List<String> get kQuoteTopics => {for (final q in kQuotes) q.topic}.toList();
