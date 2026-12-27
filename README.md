# kirizuku-extensions

Official sandboxed **Lua 5.4.9** extensions for [Kirizuku](https://github.com/kasimeka/kirizuku).

Extensions in this repository are versioned and updated **independently** of Kirizuku itself. In Kirizuku, open **Extensions -> Manage extensions -> Check for updates** to pull new versions and read release changelogs, or **Discover extensions** to browse and install modules.

## Structure

- `index.json` — the catalog that Kirizuku reads: every module, with the extension API that it is written for as `api`. Files has a repository of its own, [kiri-files](https://github.com/kasimeka/kiri-files).
- `extensions/<id>/` — each module's `manifest.lua`, `init.lua`, optional helper Lua files, and its texts in `strings/` (English and simplified Chinese).
- `scripts/build-zips.sh` — packages each module into `dist/<id>.kiri`, a zip.

## Making a Module Optional by Default

Set `default_installed = false` in a module's `index.json` entry (and `manifest.lua` if bundled). Users can still add it at any time from **Manage extensions -> Available** or **Discover extensions**.

## Cutting a Release

Raise the version in `manifest.lua` and `index.json`, then push a `v*` tag. The workflow builds the packages and attaches them to the release.

Kirizuku before 2.5.0 runs only the extensions it has: these packages need extension API v4, and are not called `.zip` so that it does not offer them.
