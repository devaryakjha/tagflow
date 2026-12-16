# Changelog

## Unreleased

- Built on `package:material_ui` instead of the deprecated
  `package:flutter/material.dart`, so `TagflowView` reads the theme of
  apps using material_ui (dark mode was falling back to a light theme).
- `TagflowView.onTask` makes task items tappable, with a screen reader
  tap action on the checkbox. The view reports the item; the app changes
  the document.
- `TagflowDisclosure` is public and can be controlled with `expanded` and
  `onExpandedChanged`, so an override can drive disclosures from outside.

## 1.0.0-dev.0

- First release: `TagflowView`, `TagflowRegistry`, `TagflowTheme` and
  semantics for every block.
- `TagflowStreamView` renders a stream of `DocumentUpdate`s.
