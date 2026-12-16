# Changelog

## Unreleased

- Tapping a task item, or activating its checkbox with a screen reader,
  sends the same `ChangeDocument` as Enter (`DocumentReader.toggleTask`).

## 1.0.0-dev.0

- First version: `DocumentReader` reads a tagflow document block by block
  on kata's `GroupedCursor`, with links, task checkboxes, disclosure toggles
  and code copy buttons as targets. Activating one returns a
  `TagflowAction` (`OpenLink`, `CopyText`, `ChangeDocument`,
  `ToggleDisclosure`).
- `TagflowReaderView` shows a reader with keyboard navigation, an outline
  on the active block and screen reader announcements.
