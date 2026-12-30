# ADHdo branding

The installed ADHdo app uses the product checkmark rather than the original Vikunja llama. The upstream artwork and reference screenshots remain in project history and some upstream store-reference assets; they are not the current ADHdo app artwork or an approved store listing.

## Source

[`source/logo.svg`](source/logo.svg) is copied byte for byte from the existing owner product repository:

- **Origin:** [ADHdo](https://github.com/bi0shacker001/ADHdo), `frontend/src/assets/logo.svg`, exact commit `42b6c846295921172761388e42a617700ccdbacb`
- **Size:** 323 bytes
- **SHA-256:** `f6e670a4caddcc17423f39855845d3b239edce613391a4a77e475b0698ceea9d`

`app/test/app/app_icons_test.dart` verifies the source hash, exact density dimensions, opaque iOS icon, transparent in-app logo and white notification artwork. Run `./build-icons.sh` with Python 3 and KDE `ksvgtopng` to regenerate the existing native icon slots. The green `#236459` and the white checkmark are derived directly from the source SVG.

The upstream project’s MIT software license and its separate name/logo notice remain in [NOTICE.md](../NOTICE.md). The original upstream store screenshot and publishing tools require independent adaptation before an ADHdo store release.
