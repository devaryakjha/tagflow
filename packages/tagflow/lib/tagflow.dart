/// A typed rich content document: blocks, spans, a JSON wire format, tree
/// patches and a content policy. Pure Dart, so it runs in apps, servers,
/// CLIs and tests alike. Render it with `tagflow_flutter`.
library;

export 'package:kiso/kiso.dart'
    show DecodeException, Place, Result, ResultCode, TreeOp;

export 'src/adapters/markdown.dart' show MarkdownAdapter;
export 'src/adapters/markdown_stream.dart';
export 'src/adapters/markdown_writer.dart';
export 'src/json/codec.dart';
export 'src/model/blocks.dart';
export 'src/model/document.dart';
export 'src/model/span.dart';
export 'src/patch/patch.dart'
    show BlockOp, DocumentPatch, DocumentUpdate, diffBlocks;
export 'src/policy/content_policy.dart';
