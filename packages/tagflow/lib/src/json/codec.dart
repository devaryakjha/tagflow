import 'package:kiso/kiso.dart';
import 'package:tagflow/src/model/blocks.dart';
import 'package:tagflow/src/model/document.dart';
import 'package:tagflow/src/model/span.dart';
import 'package:tagflow/src/patch/patch.dart';

/// The `format` of a document envelope.
const documentFormat = 'tagflow.document';

/// The current major version of the document format.
const documentFormatVersion = 1;

/// Reads and writes documents as JSON.
///
/// The JSON form is the native format of tagflow: the codec maps every
/// block type one to one, so there is no separate transport model.
/// Decoding is strict. An unknown block type, an unknown mark, a missing
/// field or a value of the wrong type fails with a [DecodeException] whose
/// path points at the bad value.
///
/// ```json
/// {
///   "format": "tagflow.document",
///   "version": 1,
///   "revision": 3,
///   "body": {
///     "blocks": [
///       {"type": "heading", "id": "h1", "level": 1, "spans": ["Hello"]},
///       {"type": "paragraph", "id": "p1", "spans": [
///         "Plain, then ",
///         {"text": "bold", "marks": ["strong"]}
///       ]}
///     ]
///   }
/// }
/// ```
///
/// A span with no marks and no link may be written as a bare string, which
/// keeps model output short. The encoder writes that form when it can.
///
/// The codec checks shape only. Run the result through a content policy
/// before rendering untrusted input.
abstract final class TagflowJson {
  /// The `tagflow.document` envelope format, version 1.
  static final format = JsonFormat<List<Block>>(
    documentFormat,
    version: documentFormatVersion,
    encode: (blocks) => {'blocks': encodeBlocks(blocks)},
    decode: (body) {
      if (body is! Map<String, Object?> ||
          body.keys.any((k) => k != 'blocks')) {
        throw const DecodeException('expected {blocks}');
      }
      return decodeBlocks(body['blocks'], path: '/blocks');
    },
  );

  /// Encodes [document] in its envelope.
  static JsonMap encodeDocument(TagflowDocument document) =>
      format.encode(document.blocks, revision: document.revision);

  /// Decodes a document envelope.
  static TagflowDocument decodeDocument(Object? json) {
    final envelope = format.decode(json);
    return _build(
      () => TagflowDocument(
        blocks: envelope.body,
        revision: envelope.revision ?? 0,
      ),
      '/body',
    );
  }

  /// Encodes [patch] for the wire.
  static JsonMap encodePatch(DocumentPatch patch) =>
      patch.toJson((op) => op.toJson(encodeBlock));

  /// Decodes a patch. Blocks inside it are decoded as strictly as a
  /// document.
  static DocumentPatch decodePatch(Object? json) =>
      Patch.fromJson(json, (op) => TreeOp.fromJson(op, decodeBlock));

  /// Encodes [blocks] without an envelope, for patches and embeds.
  static List<Object?> encodeBlocks(List<Block> blocks) => [
    for (final block in blocks) encodeBlock(block),
  ];

  /// Decodes a list of blocks found at [path].
  ///
  /// With [assignIds], a block may leave out its `id`, and gets one from its
  /// position, the same scheme `MarkdownAdapter` uses: `b0`, `b1`, then
  /// `b1.0` for the first child of `b1`. This suits model output, where
  /// asking a model for unique ids wastes tokens and invites collisions.
  /// Explicit ids still win, and a collision with an assigned id fails as a
  /// duplicate.
  static List<Block> decodeBlocks(
    Object? json, {
    String path = '',
    bool assignIds = false,
  }) => _blocks(json, path, assignIds ? '' : null);

  /// Decodes blocks; [parentId] is null when ids are required, or the id
  /// that assigned ids extend ('' at the top level).
  static List<Block> _blocks(Object? json, String path, String? parentId) {
    final list = _list(json, path);
    return [
      for (var i = 0; i < list.length; i++)
        _block(list[i], '$path/$i', switch (parentId) {
          null => null,
          '' => 'b$i',
          final parent => '$parent.$i',
        }),
    ];
  }

  /// Encodes one block.
  static Map<String, Object?> encodeBlock(Block block) => switch (block) {
    ParagraphBlock(:final id, :final spans) => {
      'type': 'paragraph',
      'id': id,
      'spans': encodeSpans(spans),
    },
    HeadingBlock(:final id, :final level, :final spans) => {
      'type': 'heading',
      'id': id,
      'level': level,
      'spans': encodeSpans(spans),
    },
    ListBlock(:final id, :final items, :final ordered, :final start) => {
      'type': 'list',
      'id': id,
      if (ordered) 'ordered': true,
      if (start != 1) 'start': start,
      'items': encodeBlocks(items),
    },
    ListItem(:final id, :final children, :final checked) => {
      'type': 'item',
      'id': id,
      'checked': ?checked,
      'children': encodeBlocks(children),
    },
    QuoteBlock(:final id, :final children) => {
      'type': 'quote',
      'id': id,
      'children': encodeBlocks(children),
    },
    CalloutBlock(:final id, :final tone, :final title, :final children) => {
      'type': 'callout',
      'id': id,
      'tone': tone.name,
      if (title.isNotEmpty) 'title': encodeSpans(title),
      'children': encodeBlocks(children),
    },
    DisclosureBlock(
      :final id,
      :final summary,
      :final children,
      :final initiallyExpanded,
    ) =>
      {
        'type': 'disclosure',
        'id': id,
        'summary': encodeSpans(summary),
        if (initiallyExpanded) 'expanded': true,
        'children': encodeBlocks(children),
      },
    CodeBlock(:final id, :final text, :final language) => {
      'type': 'code',
      'id': id,
      'language': ?language,
      'text': text,
    },
    ImageBlock(
      :final id,
      :final url,
      :final alt,
      :final width,
      :final height,
    ) =>
      {
        'type': 'image',
        'id': id,
        'url': url.toString(),
        if (alt.isNotEmpty) 'alt': alt,
        'width': ?width,
        'height': ?height,
      },
    DividerBlock(:final id) => {'type': 'divider', 'id': id},
    TableBlock(:final id, :final columns, :final rows, :final headerRows) => {
      'type': 'table',
      'id': id,
      'columns': [for (final column in columns) column.name],
      if (headerRows > 0) 'headerRows': headerRows,
      'rows': [
        for (final row in rows)
          [for (final cell in row) encodeBlocks(cell.children)],
      ],
    },
    EmbedBlock(:final id, :final type, :final attributes, :final children) => {
      'type': type,
      'id': id,
      if (attributes.isNotEmpty) 'attributes': attributes,
      if (children.isNotEmpty) 'children': encodeBlocks(children),
    },
  };

  /// Decodes one block found at [path].
  static Block decodeBlock(Object? json, {String path = ''}) =>
      _block(json, path, null);

  static Block _block(Object? json, String path, String? assignedId) {
    final fields = _Reader(json, path);
    final type = fields.string('type');
    final id = assignedId != null && !fields.has('id')
        ? assignedId
        : fields.string('id');
    // With assigned ids, children extend this block's id.
    final r = assignedId == null ? fields : _Reader(json, path, id);
    return _build(
      () => switch (type) {
        'paragraph' => ParagraphBlock(id: id, spans: r.spans('spans')),
        'heading' => HeadingBlock(
          id: id,
          level: r.integer('level'),
          spans: r.spans('spans'),
        ),
        'list' => ListBlock(
          id: id,
          ordered: r.optionalBool('ordered') ?? false,
          start: r.optionalInteger('start') ?? 1,
          items: [
            for (final (i, item) in r.blocks('items').indexed)
              if (item is ListItem)
                item
              else
                throw DecodeException(
                  'a list holds only items',
                  path: '$path/items/$i',
                ),
          ],
        ),
        'item' => ListItem(
          id: id,
          checked: r.optionalBool('checked'),
          children: r.blocks('children'),
        ),
        'quote' => QuoteBlock(id: id, children: r.blocks('children')),
        'callout' => CalloutBlock(
          id: id,
          tone: r.enumValue('tone', CalloutTone.values),
          title: r.has('title') ? r.spans('title') : const [],
          children: r.blocks('children'),
        ),
        'disclosure' => DisclosureBlock(
          id: id,
          summary: r.spans('summary'),
          initiallyExpanded: r.optionalBool('expanded') ?? false,
          children: r.blocks('children'),
        ),
        'code' => CodeBlock(
          id: id,
          text: r.string('text'),
          language: r.optionalString('language'),
        ),
        'image' => ImageBlock(
          id: id,
          url: r.uri('url'),
          alt: r.optionalString('alt') ?? '',
          width: r.optionalDouble('width'),
          height: r.optionalDouble('height'),
        ),
        'divider' => DividerBlock(id: id),
        'table' => _table(id, r),
        _ when type.contains('.') => EmbedBlock(
          id: id,
          type: type,
          attributes: r.has('attributes')
              ? r.child('attributes').value
              : const {},
          children: r.has('children') ? r.blocks('children') : const [],
        ),
        _ => throw DecodeException(
          'unknown block type $type',
          path: '$path/type',
        ),
      },
      path,
    );
  }

  /// Encodes [spans], writing plain spans as bare strings.
  static List<Object?> encodeSpans(List<Span> spans) => [
    for (final span in spans)
      if (span.marks.isEmpty && span.link == null)
        span.text
      else
        {
          'text': span.text,
          if (span.marks.isNotEmpty)
            'marks': [for (final mark in span.marks) mark.name],
          if (span.link case final link?) 'link': link.toString(),
        },
  ];

  /// Decodes a list of spans found at [path].
  static List<Span> decodeSpans(Object? json, {String path = ''}) {
    final list = _list(json, path);
    return [for (var i = 0; i < list.length; i++) _span(list[i], '$path/$i')];
  }

  static Span _span(Object? json, String path) {
    if (json is String) return Span(json);
    final r = _Reader(json, path);
    return Span(
      r.string('text'),
      marks: {
        if (r.has('marks'))
          for (final (i, name) in _list(
            r.value['marks'],
            '$path/marks',
          ).indexed)
            _enumByName(name, Mark.values, '$path/marks/$i'),
      },
      link: r.has('link') ? r.uri('link') : null,
    );
  }

  static TableBlock _table(String id, _Reader r) {
    final columns = [
      for (final (i, name) in _list(
        r.value['columns'],
        '${r.path}/columns',
      ).indexed)
        _enumByName(name, ColumnAlignment.values, '${r.path}/columns/$i'),
    ];
    final rows = [
      for (final (i, row) in _list(r.value['rows'], '${r.path}/rows').indexed)
        [
          for (final (j, cell) in _list(row, '${r.path}/rows/$i').indexed)
            TableCell(
              children: _blocks(
                cell,
                '${r.path}/rows/$i/$j',
                r.idBase == null ? null : '$id.$i.$j',
              ),
            ),
        ],
    ];
    return TableBlock(
      id: id,
      columns: columns,
      rows: rows,
      headerRows: r.optionalInteger('headerRows') ?? 0,
    );
  }
}

/// Runs [build], turning a constructor's [ArgumentError] (blank id,
/// duplicate id, bad heading level) into a [DecodeException].
T _build<T>(T Function() build, String path) {
  try {
    return build();
    // Constructors report invalid values as ArgumentError; at a decode
    // boundary those are data errors, not programmer errors.
    // ignore: avoid_catching_errors
  } on ArgumentError catch (error) {
    throw DecodeException(
      '${error.name ?? 'value'} ${error.message}: ${error.invalidValue}',
      path: path,
    );
  }
}

List<Object?> _list(Object? json, String path) {
  if (json is List<Object?>) return json;
  throw DecodeException('expected a list', path: path);
}

T _enumByName<T extends Enum>(Object? name, List<T> values, String path) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  throw DecodeException('unknown value $name', path: path);
}

final class _Reader {
  _Reader(Object? json, this.path, [this.idBase])
    : value = json is Map<String, Object?>
          ? json
          : throw DecodeException('expected an object', path: path);

  final Map<String, Object?> value;
  final String path;

  /// The id children's assigned ids extend, or null when ids are required.
  final String? idBase;

  bool has(String key) => value[key] != null;

  T _get<T>(String key, String expected) {
    final field = value[key];
    if (field is T) return field;
    throw DecodeException(
      field == null ? 'missing $key' : 'expected $expected',
      path: '$path/$key',
    );
  }

  T? _optional<T>(String key, String expected) =>
      has(key) ? _get<T>(key, expected) : null;

  String string(String key) => _get<String>(key, 'a string');
  String? optionalString(String key) => _optional<String>(key, 'a string');
  int integer(String key) => _get<int>(key, 'an integer');
  int? optionalInteger(String key) => _optional<int>(key, 'an integer');
  bool? optionalBool(String key) => _optional<bool>(key, 'a boolean');
  double? optionalDouble(String key) =>
      _optional<num>(key, 'a number')?.toDouble();

  _Reader child(String key) =>
      _Reader(_get<Map<String, Object?>>(key, 'an object'), '$path/$key');

  Uri uri(String key) {
    final raw = string(key);
    return Uri.tryParse(raw) ??
        (throw DecodeException('malformed URL', path: '$path/$key'));
  }

  T enumValue<T extends Enum>(String key, List<T> values) =>
      _enumByName(string(key), values, '$path/$key');

  List<Span> spans(String key) =>
      TagflowJson.decodeSpans(value[key], path: '$path/$key');

  List<Block> blocks(String key) =>
      TagflowJson._blocks(value[key], '$path/$key', idBase);
}
