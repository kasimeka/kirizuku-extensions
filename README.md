# kirizuku-extensions

Official sandboxed **Lua 5.4.9** extensions for [Kirizuku](https://github.com/kasimeka/kirizuku).

Extensions in this repository are versioned and updated **independently** of Kirizuku itself. In Kirizuku, open **Extensions -> Manage extensions -> Check for updates** to pull new versions and read release changelogs, or **Discover extensions** to browse and install modules.

## Structure

- `index.json` — multi-module catalog read by Kirizuku's discovery and update checker.
- `extensions/<id>/` — each module's `manifest.lua`, `init.lua`, and optional helper Lua files.
- `scripts/build-zips.sh` — packages each module into `dist/<id>.zip`.

## Making a Module Optional by Default

Set `default_installed = false` in a module's `index.json` entry (and `manifest.lua` if bundled). Users can still add it at any time from **Manage extensions -> Available** or **Discover extensions**.

## Cutting a Release

```sh
./scripts/build-zips.sh
gh release create v1.0.1 dist/*.zip --title "v1.0.1" --notes "Changelog..."
```
