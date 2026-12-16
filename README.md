<p align="center">
  <img src="assets/dark/icon.svg" alt="Tagflow" width="80" height="80" />
</p>

<h1 align="center">Tagflow</h1>

<p align="center">A typed rich content document for Dart, rendered natively in Flutter.</p>

<p align="center">
  <a href="https://github.com/karyalabs/tagflow/actions/workflows/ci.yml"><img src="https://github.com/karyalabs/tagflow/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
</p>

> **Rebuild in progress.** This branch is the ground-up `1.0` rebuild. If you
> use `0.0.x`, follow the [stable branch](https://github.com/karyalabs/tagflow/tree/stable).

## Packages

- [`tagflow`](packages/tagflow): pure Dart. The sealed block and span model,
  its JSON wire format, the content policy, and the Markdown (with streaming)
  and HTML adapters.
- [`tagflow_flutter`](packages/tagflow_flutter): `TagflowView`, the component
  registry, a typed theme and semantics for every block.
- [`tagflow_kata`](packages/tagflow_kata): reads documents block by block
  on a kata cursor, with links, tasks, disclosures and copy buttons as
  targets.

```dart
TagflowView(
  document: const MarkdownAdapter().parse(answer),
  onLink: launchUrl,
)
```

Contributor guide: [AGENTS.md](AGENTS.md).

## License

MIT. See [LICENSE](LICENSE).
