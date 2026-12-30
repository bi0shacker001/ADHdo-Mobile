# ADHdo Mobile

Android and iOS companion for the self-hosted ADHdo task application. This fork maintains the existing Flutter client from [Vikunja](https://github.com/go-vikunja/app), including offline sync, widgets, reminders and native browser OAuth 2.0/PKCE login. Enter your own ADHdo server; there is no public shared demo shortcut. The app uses a separate installation identity and does not migrate credentials from the Vikunja app.

Initial upstream source: `288f6f14908a0b3d67a156775eadc7eb5df9917d`. Preserve the upstream MIT license and notices. ADHdo branding derives from the product's own SVG (ADHdo server source `42b6c846295921172761388e42a617700ccdbacb`, `frontend/src/assets/logo.svg`). Upstream references in source and notices identify the original project, not an official Vikunja release.

## Development

See [upstream development guide](docs/development.md). Use the Flutter version pinned in `tool/ci/pins.sh`, Android SDK or macOS with Xcode, and `flutter pub get` at the root. Run `tool/ci/checks.sh` and `tool/ci/test.sh` for the existing qualification. Development is on `develop`; release builds, signing and publication must use separately configured ADHdo release channels, not the upstream store credentials or upstream release automation. Promoting qualified source to `unstable` runs the same native checks and retains an unsigned Android APK and an unsigned iOS application archive, each labeled with the exact commit. These are qualification artifacts, not installable releases; production distribution needs separate ADHdo signing credentials and distribution information.

The server's native `/api/v2` and OAuth endpoints remain authoritative; do not substitute application version numbers for API capabilities. Healthcare-only server restrictions must still be enforced by the server. Native device verification and Authentik enrollment are required before rollout.

## License

The upstream app is MIT licensed, with third-party notices in [NOTICE.md](NOTICE.md) and the full [LICENSE](LICENSE). See [contributing terms](CONTRIBUTING.md). The Vikunja name and logo are not part of the MIT license; the ADHdo app uses its own product identity.
