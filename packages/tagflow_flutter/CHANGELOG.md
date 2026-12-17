# Changelog

## Unreleased

- **Breaking:** no design system dependency. tagflow_flutter now uses only
  `package:flutter/widgets.dart`, so apps built without Material (such as
  Canvas) no longer pull it in.
  - `TagflowTheme` is a plain class, not a `ThemeExtension`, and
    `TagflowTheme.fromTheme` is gone. Use `TagflowThemeScope` to theme
    many views, or `TagflowTheme.fallback(brightness: ...)`, which a view
    uses on its own for the platform's brightness.
  - `selectable` uses a `SelectableRegion` with no toolbar; wrap the view
    in your own selection area for one.
- `TagflowView.onTask` makes task items tappable, with a screen reader
  tap action on the checkbox. The view reports the item; the app changes
  the document.
- `TagflowDisclosure` is public and can be controlled with `expanded` and
  `onExpandedChanged`, so an override can drive disclosures from outside.

## 1.0.0-dev.0

- First release: `TagflowView`, `TagflowRegistry`, `TagflowTheme` and
  semantics for every block.
- `TagflowStreamView` renders a stream of `DocumentUpdate`s.
