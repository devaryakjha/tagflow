# Contributing to Tagflow

We love your input! We want to make contributing to Tagflow as easy and transparent as possible, whether it's:

- Reporting a bug
- Discussing the current state of the code
- Submitting a fix
- Proposing new features
- Becoming a maintainer

## We Develop with Github

We use GitHub to host code, to track issues and feature requests, as well as accept pull requests.

## We Use [Github Flow](https://docs.github.com/en/get-started/using-github/github-flow)

Pull requests are the best way to propose changes to the codebase. We actively welcome your pull requests:

1. Fork the repo and create your branch from `main`.
2. If you've added code that should be tested, add tests.
3. If you've changed APIs, update the documentation.
4. Ensure `dart run melos run validate` passes.
5. Make sure your code follows the existing style.
6. Issue that pull request!

## Architecture and Workflow

Read [AGENTS.md](AGENTS.md) first. It covers the runtime architecture
(`TagflowDocument`, adapters, content policy, component registry, patches),
the workspace commands, and the conventions reviewers check for.

## Code Style and Standards

### Dart Code Style

- Follow the [Dart Style Guide](https://dart.dev/guides/language/effective-dart/style)
- Use the provided analysis_options.yaml
- Run `dart format` before committing
- Ensure there are no analyzer warnings

### HTML Support Standards

When adding support for HTML elements and attributes:

1. Follow standard HTML specifications
2. Implement attributes according to their standard behavior
   - Example: table `border` attribute affects outer border width and adds 1px borders to cells
3. Document any deviations from standard HTML behavior
4. Add appropriate test cases

### Golden Tests

Golden tests (tagged `golden`) in `packages/tagflow_flutter/test/goldens/`
render every block type in light and dark themes with bundled fonts. Baselines
are rendered on Linux with the Flutter version in `.fvmrc`, so regenerate them
there only: `dart run melos run goldens:update`. Skip them on macOS or
Windows with `flutter test --exclude-tags golden`.

## License

By contributing, you agree that your contributions will be licensed under its MIT License.

## References

- [Flutter Documentation](https://docs.flutter.dev/)
- [Dart Documentation](https://dart.dev/guides)
