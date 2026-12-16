/// A typed rich content document: blocks, spans, a JSON wire format, tree
/// patches and a content policy. Pure Dart, so it runs in apps, servers,
/// CLIs and tests alike. Render it with `tagflow_flutter`.
library;

export 'src/adapters/markdown.dart' show MarkdownAdapter;
export 'src/adapters/markdown_stream.dart';
export 'src/json/codec.dart';
export 'src/model/blocks.dart';
export 'src/model/document.dart';
export 'src/model/span.dart';
export 'src/policy/content_policy.dart';
