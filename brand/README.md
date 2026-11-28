# Ember brand kit

See [BRAND.md](BRAND.md) for the token reference, web setup, and font requirements.

## Flutter setup

The standalone Flutter helpers target Flutter 3.50.1 and Dart 3.14.0. Add `material_ui: 1.11.1` under `dependencies` in the consuming app's `pubspec.yaml`. Import `package:material_ui/material_ui.dart` for Material widgets and types, then copy the files from `flutter/` into the app.

Run `mise exec -- node brand/tools/build.mjs` from the Kaname repository root to regenerate `tokens.css` and `flutter/ember_tokens.dart` from `tokens.json`. Do not edit the generated files. The Kaname Ember package has its own generator and does not copy the standalone Dart output.
