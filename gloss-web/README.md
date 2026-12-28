# Gloss Editor

The web editor for [Gloss](https://github.com/VolmitSoftware/Gloss) documents, at [gloss.volmitsoftware.com](https://gloss.volmitsoftware.com/). It is a static page written in Dart with [Arcane UI](https://pub.dev/packages/arcane_ui). Documents stay in the browser and reach a server only after `/gloss editor pair`.

- `app/` is the editor in plain Dart: documents, checks, previews, screens and their tests, which run without a browser.
- `web/` puts it on a page: storage, files, connections, canvas and WebGL.
- `block_stage/` draws the 3D picture of every stage, with [its own README](block_stage/README.md). The Animus Editor has the same package.
- `mcp_link/` connects the editor to MCP clients on the same computer, with [its own README](mcp_link/README.md). The other editors have the same package.
- `tool/` builds the page and checks it in a browser.

The page reaches a server directly or over [the relay of all Volmit editors](https://github.com/VolmitSoftware/VolmLib/tree/master/editor-relay). [The protocol](../schema/editor/README.md) lies with the schemas.

The plugin decides what a document may contain. The tests compare the editor with its sources, defaults and schemas in this repository; `GLOSS_REPOSITORY` names another checkout.

## Build

Dart 3.13.5 and Python 3:

```bash
(cd block_stage && dart pub get --enforce-lockfile)
(cd mcp_link && dart pub get --enforce-lockfile)
(cd app && dart pub get --enforce-lockfile)
(cd web && dart pub get --enforce-lockfile)
tool/web.sh
```

`build/jaspr/` is the page for Hosting and `build/local/` the one for a disk. `BUILD_DIR` names another folder than `build`.

## Open

Open `build/local/index.html` with a double click. Everything works there except pairing, because a server refuses a page that has no address. In Chrome every HTML file that is opened from disk can read what this page stores, the workspaces and the key of its `gloss-mcp.mjs` too.

To pair during development, serve `build/jaspr/` and point the pretend server at it, in `app/`:

```bash
dart run tool/fake_server/main.dart --port 9806 --editor-url http://127.0.0.1:8808
```

It prints a pairing link. `--data` reads the documents of a `plugins/Gloss` folder.

## MCP

**Agent access (MCP)** at the bottom right of an open workspace lets a program on the computer read the documents, and change them in the browser. Its tools are in `app/lib/mcp/surface.dart`. `tool/web.sh` writes them into `gloss-mcp.mjs`, the program that a person downloads from the panel and adds to an MCP client. It needs Node 20.

The access is off after every start, and goes off with another workspace or server. Every edit of a program is one step for undo. Nothing reaches a server until the person presses Publish.

## Test

```bash
(cd block_stage && dart analyze && dart test)
(cd mcp_link && dart analyze && dart test && node --test program/test/*.test.mjs)
(cd app && dart analyze && dart test)
(cd web && dart analyze)
node --test web/test/channel_filters_engine_test.cjs
```

`dart test -x socket` leaves out the tests that open a port. The checks in the browser need Node 22 and Playwright (`PLAYWRIGHT_MODULE` names its folder, `BROWSER` the program of another Chrome) and the finished build, but no server:

```bash
for check in tool/checks/*.cjs tool/walk.cjs; do node "$check"; done
```

`node tool/walk.cjs` is the full walk: every screen, menu and dialog at 1600, 768 and 390 px, light and dark, from the web and from disk. `node tool/walk.cjs --short` goes through the hosted build only, with one theme for each width and every menu at one width, and is what the workflow runs. The names of parts, such as `screens dialogs`, limit either one, and `PICTURES=folder` keeps a picture of every place. `node tool/scale.cjs` measures a server with 1000 documents, and `WIDTH=390` does it on a phone.

`node tool/film.cjs` films the clips of the documentation into `build/clips/`, the scenes of `tool/scenes.cjs` or the ones that are named. It needs ffmpeg; `REHEARSE=1` goes through them without a film.

Languages are in [`app/l10n/`](app/l10n/README.md).

## Release

A push to `master` that touches the editor, the plugin or the schemas runs [the workflow](../.github/workflows/gloss-web-firebase-hosting.yml): it tests, builds, deploys to the Firebase site `gloss-editor` and compares the published script with the one it built. It needs the service account of that site in the repository secret `FIREBASE_SERVICE_ACCOUNT_GLOSS_EDITOR`.
