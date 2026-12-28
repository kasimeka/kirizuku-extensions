# kirizuku-extensions

Official sandboxed **Lua 5.4.9** extensions for [kirizuku](https://github.com/kasimeka/kirizuku).

Extensions in this repository are versioned and updated **independently** of kirizuku itself. In kirizuku, open **Extensions -> Manage extensions -> Check for updates** to pull new versions and read release changelogs, or **Discover extensions** to browse and install modules.

## Structure

- `index.json` — the catalog that kirizuku reads: every module, with the extension API that it is written for as `api`. Files and App manager have repositories of their own, [kiri-files](https://github.com/kasimeka/kiri-files) and [kiri-app-manager](https://github.com/kasimeka/kiri-app-manager).
- `extensions/<id>/` — each module's `manifest.lua`, `init.lua`, optional helper Lua files, and its texts in `strings/` (English and simplified Chinese).
- `scripts/build-zips.sh` — packages each module into `dist/<id>.zip`.

## Making a Module Optional by Default

Set `default_installed = false` in a module's `index.json` entry (and `manifest.lua` if bundled). Users can still add it at any time from **Manage extensions -> Available** or **Discover extensions**.

## Cutting a Release

Raise the version in `manifest.lua` and `index.json`, then push a `v*` tag. The workflow builds the packages and attaches them to the release.

kirizuku before 2.12.0 runs only the extensions it has: these packages need extension API v6.
