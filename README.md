   <div align="center">

<img src="images/icon/gloss-256.png" alt="Gloss" width="128"/>

# Gloss

Server polish and display suite: holograms, menus, scoreboards, tablist, emoji chat, chat bubbles, damage indicators and display-backed drops — in one plugin.

</div>

## Features

- **Holograms** — TextDisplay-based floating text with per-player placeholder rendering, hotloadable JSON files, native display scaling and full command management.
- **Scoreboards** — JSON-defined sidebars with primary/world defaults, permission-gated boards and per-group defaults.
- **Tablist** — configurable header/footer and per-group player list names.
- **Emoji** — `:emoji:` and trigger replacement in chat with tab completion and per-emoji permissions.
- **Chat bubbles** — messages float above the speaker's head, stack, and fly away as they expire.
- **Damage indicators** — floating damage and healing numbers measured from actual applied health deltas, with exact Paper critical-hit conditions and a hot-reloading JSON profile for formats, continuous ballistic motion, spin, scale, fade, limits and per-viewer filters.
- **Menus and previews** — packet-only holographic menus, persistent world panels and look-at container previews.
- **Dropped items** — configurable labels plus optional display-backed block and item models while the native item remains authoritative.
- **Animations** — frame-based text animations usable in any hologram, board or tablist line via `|animation.<id>|`.
- **MOTD** — randomized, color-filtered server list MOTD.

Rendered text supports bounded `{{ ... }}` expressions with native `player.*` and `server.*` values. PlaceholderAPI remains optional: `papi(...)` and `papiNumber(...)` use it when installed, while the standard player and server keys resolve from Gloss itself when it is absent.

Container-preview discovery uses a fair, deduplicated queue capped at ten players per tick. Open previews keep entity-tick target tracking, while stationary viewers are added through a 100-tick fallback sweep.

## Requirements

- A 26.1.2 – 26.4.1 server: Paper, Purpur, Leaf, Folia, Canvas or Spigot, using a build available for that Minecraft version.
- Java 25.
- Optional: PlaceholderAPI (placeholders in any rendered line), Vault (permission-group tablist names and default boards).

## Commands

`/gloss` (aliases `gl`, `glo`, `gg`) is the root; `/hologram` (`holo`, `h`) and `/board` (`sb`, `bd`) jump straight into their subtrees. Run `/gloss help` in game for the full paged menu.

## Building

```
git clone https://github.com/VolmitSoftware/Gloss.git
cd Gloss
./gradlew build       # full gate: tests + spigot-compatibility compile + shaded jar
./gradlew shadowJar   # just the plugin jar
```

Java 25 is required. A `VolmLib` checkout beside this folder is used when its `volmLibVersion` is the same as in `gradle.properties` here; another version stops the build. `-PuseLocalVolmLib=false` takes the published VolmLib.

## Web editor

The editor, written in Dart with [Arcane UI](https://pub.dev/packages/arcane_ui), lives in [`gloss-web/`](gloss-web/README.md) and is hosted at
[gloss.volmitsoftware.com](https://gloss.volmitsoftware.com/). It builds independently
of Gradle and tests its format contracts against this repository's plugin sources.
Its README says how to build, test and open it. `gloss-web/tool/web.sh` builds the
site and a copy that opens from disk.

Pair a browser with `/gloss editor pair`. The link it prints opens once, within 10 minutes, and the
pairing then lasts 7 days after its last use. `/gloss editor status` shows the listener, the relay and the
server fingerprint, `/gloss editor tokens` lists paired browsers, and `/gloss editor revoke <token|all>`
ends them. The plugin serves the editor API itself, directly on `127.0.0.1:9799` or through the relay
(`relayUrl`), which the server connects out to so no port has to be opened. The listener opens with the
first pairing. A link names `127.0.0.1` only for a player on the server's own computer. Settings live
under `[editor]` in `gloss.toml`. [`schema/editor/README.md`](schema/editor/README.md) describes the API,
pairing and every setting. The relay serves the editors of all Volmit plugins and lives in
[VolmLib](https://github.com/VolmitSoftware/VolmLib/tree/master/editor-relay), with how to run your own.

The [Hosting workflow](.github/workflows/gloss-web-firebase-hosting.yml) validates
relevant pull requests and deploys after relevant pushes to `master`, including
editor changes and plugin source, test-resource, or schema changes.

## Data layout

Gloss never creates a folder it has nothing to put in. Only the commented `gloss.toml`, the sparse
`language.yml` message override, and the shipped defaults of enabled features exist after a first
boot; every other folder appears the moment something is written into it, and stays gone otherwise.

```
plugins/Gloss/
├── gloss.toml                       language, metrics and global runtime controls; always
├── language.yml                     sparse message overrides only; always
├── tablist.json                     shipped default, while tablist is enabled
├── motd.json                        shipped default, while motd is enabled (off by default)
├── boards/<id>.json                 2 shipped defaults, while boards are enabled
├── emoji/<id>.json                  shipped defaults, while emoji is enabled
├── animations/<id>.json             10 shipped defaults, while animations are enabled
├── bubbles/<id>.json                shipped default, while chat bubbles are enabled
├── damage-indicators/default.json   shipped default, while damage indicators are enabled
├── real-drops/default.json          shipped default, while real drops are enabled
├── previews/<name>.json             14 shipped defaults, while container previews are enabled
├── holograms/<id>.json              on the first hologram
├── menus/default.json               shipped starter menu, while menus are enabled
├── menus/<path>.json                additional authored menus
├── images/<path>                    when an operator drops an image in
├── panels/<path>.json               on the first panel
├── editor/identity.json             editor key and fingerprint, while the editor is enabled
├── editor/tokens.json               paired browsers (token hashes only), on the first pairing
├── editor-sync-transactions/        during an editor sync publication
├── editor-sync-backups/<id>/        on the first completed editor sync publication
└── import-backups/<timestamp>/      on a legacy data import that has something to migrate
```

Configuration, localization and content documents hotload. Edit them on disk and the change applies
in game without a restart. Deleting a folder is safe: Gloss reads what is there and recreates only
what it writes. Panel files also apply stable edits, additions and deletions automatically, retaining
the last working definition when an edit is invalid.
