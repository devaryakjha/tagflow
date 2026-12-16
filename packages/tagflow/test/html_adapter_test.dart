import 'package:tagflow/html.dart';
import 'package:tagflow/tagflow.dart';
import 'package:test/test.dart';

List<Block> parse(String html, {ContentPolicy? policy}) =>
    HtmlAdapter(policy: policy ?? const ContentPolicy()).parse(html).blocks;

ParagraphBlock p(String id, List<Span> spans) =>
    ParagraphBlock(id: id, spans: spans);

final url = Uri.parse('https://a.dev');

void main() {
  group('HtmlAdapter maps', () {
    final cases = <String, (String, List<Block>)>{
      'paragraphs and headings': (
        '<p>a</p><h2>b</h2>',
        [
          p('b0', [Span('a')]),
          HeadingBlock(id: 'b1', level: 2, spans: [Span('b')]),
        ],
      ),
      'inline marks, links and line breaks': (
        '<p><b>b</b><i>i</i><u>u</u><del>s</del><kbd>k</kbd><sup>1</sup>'
            '<sub>2</sub> <a href="https://a.dev"><em>x</em></a>y<br>z</p>',
        [
          p('b0', [
            Span('b', marks: const {Mark.strong}),
            Span('i', marks: const {Mark.emphasis}),
            Span('u', marks: const {Mark.underline}),
            Span('s', marks: const {Mark.strikethrough}),
            Span('k', marks: const {Mark.code}),
            Span('1', marks: const {Mark.superscript}),
            Span('2', marks: const {Mark.subscript}),
            Span(' '),
            Span('x', marks: const {Mark.emphasis}, link: url),
            Span('y\nz'),
          ]),
        ],
      ),
      'ordered lists with start and task items': (
        '<ol start="3"><li>a</li><li><input type="checkbox" checked> b</li> '
            '<li><p><input type="checkbox">c</p></li></ol>',
        [
          ListBlock(
            id: 'b0',
            ordered: true,
            start: 3,
            items: [
              ListItem(
                id: 'b0.0',
                children: [
                  p('b0.0.0', [Span('a')]),
                ],
              ),
              ListItem(
                id: 'b0.1',
                checked: true,
                children: [
                  p('b0.1.0', [Span('b')]),
                ],
              ),
              ListItem(
                id: 'b0.2',
                checked: false,
                children: [
                  p('b0.2.0', [Span('c')]),
                ],
              ),
            ],
          ),
        ],
      ),
      'blockquotes, code blocks and dividers': (
        '<blockquote>q</blockquote>'
            '<pre><code class="language-dart">a  b\n</code></pre><hr>',
        [
          QuoteBlock(
            id: 'b0',
            children: [
              p('b0.0', [Span('q')]),
            ],
          ),
          CodeBlock(id: 'b1', text: 'a  b', language: 'dart'),
          DividerBlock(id: 'b2'),
        ],
      ),
      'inline images hoisted out of the paragraph': (
        '<p>a <img src="https://a.dev/i.png" alt="i" width="20" height="10">'
            ' b</p>',
        [
          p('b0', [Span('a')]),
          ImageBlock(
            id: 'b1',
            url: Uri.parse('https://a.dev/i.png'),
            alt: 'i',
            width: 20,
            height: 10,
          ),
          p('b2', [Span('b')]),
        ],
      ),
      'tables with leading th rows padded to the widest row': (
        '<table><tr><th>h1</th><th>h2</th></tr><tr><td>c</td></tr></table>',
        [
          TableBlock(
            id: 'b0',
            columns: const [ColumnAlignment.start, ColumnAlignment.start],
            headerRows: 1,
            rows: [
              [
                TableCell.text(id: 'b0.0.0.0', spans: [Span('h1')]),
                TableCell.text(id: 'b0.0.1.0', spans: [Span('h2')]),
              ],
              [
                TableCell.text(id: 'b0.1.0.0', spans: [Span('c')]),
                TableCell(children: const []),
              ],
            ],
          ),
        ],
      ),
      'details to an expanded disclosure': (
        '<details open><summary>More <b>info</b></summary><p>x</p></details>',
        [
          DisclosureBlock(
            id: 'b0',
            initiallyExpanded: true,
            summary: [
              Span('More '),
              Span('info', marks: const {Mark.strong}),
            ],
            children: [
              p('b0.0', [Span('x')]),
            ],
          ),
        ],
      ),
      'loose and transparent content into paragraphs': (
        'a <span>b</span><div>c</div><section><p>d</p></section>',
        [
          p('b0', [Span('a b')]),
          p('b1', [Span('c')]),
          p('b2', [Span('d')]),
        ],
      ),
    };
    for (final MapEntry(key: name, value: (html, blocks)) in cases.entries) {
      test(name, () => expect(parse(html), blocks));
    }
  });

  test('should read the header rows of a thead', () {
    final table =
        parse(
              '<table><tbody><tr><td>b</td></tr></tbody>'
              '<thead><tr><td>h</td></tr></thead></table>',
            ).single
            as TableBlock;
    expect(table.headerRows, 1);
    final cell = table.rows.first.single.children.single as ParagraphBlock;
    expect(plainText(cell.spans), 'h');
  });

  test('should collapse whitespace outside pre', () {
    expect(
      parse('<p>\n  Read <a href="https://a.dev"> docs </a>\n now  </p>'),
      [
        p('b0', [Span('Read '), Span('docs ', link: url), Span('now')]),
      ],
    );
    expect(parse(' \n <div>\n </div> '), isEmpty);
  });

  test('should remove blocked tags and their content', () {
    expect(parse('<p>a<script>alert(1)</script><button>b</button></p>'), [
      p('b0', [Span('a')]),
    ]);
  });

  test('should keep placeholders for blocked tags and media on request', () {
    final blocks = parse(
      '<iframe></iframe><video>fallback</video>',
      policy: const ContentPolicy(keepPlaceholders: true),
    );
    expect(
      [for (final block in blocks) (block as EmbedBlock).attributes['source']],
      ['iframe', 'video'],
    );
  });

  test('should drop a javascript link but keep its text', () {
    expect(parse('<p><a href="javascript:alert(1)">x</a></p>'), [
      p('b0', [Span('x')]),
    ]);
  });

  test('should drop images the policy rejects', () {
    expect(parse('<img src="data:image/png;base64,AA">'), isEmpty);
  });

  test('should honor unique id attributes and fall back on collision', () {
    final blocks = parse(
      '<p id="intro">a</p><p id="intro">b</p><p id="b0">c</p>',
    );
    expect(blocks.map((b) => b.id), ['intro', 'b1', 'b2']);
  });

  test('should drop blocks past the depth limit', () {
    final html = '${'<blockquote>' * 100}x${'</blockquote>' * 100}';
    final document = const HtmlAdapter(
      policy: ContentPolicy(maxDepth: 3),
    ).parse(html);
    expect(document.allBlocks.length, 3);
    expect(document.allBlocks.whereType<ParagraphBlock>(), isEmpty);
  });

  test('should stop at the block limit', () {
    final blocks = parse(
      '<p>a</p><p>b</p><p>c</p>',
      policy: const ContentPolicy(maxBlocks: 2),
    );
    expect(blocks.map((b) => b.id), ['b0', 'b1']);
  });

  test('should survive deeply nested inline elements', () {
    final html = '${'<span>' * 5000}x${'</span>' * 5000}<p>y</p>';
    expect(parse(html).map((b) => b.id), contains('b0'));
  });
}
