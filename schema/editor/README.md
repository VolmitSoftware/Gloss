# Editor API protocol

The Gloss plugin serves the web editor API itself. A browser pairs once with a link that works for 10
minutes and gets a token that lasts 7 days after its last use. The API is reachable two ways:

- the plugin's own HTTP listener, `http://127.0.0.1:9799/gloss/v1/...` by default, with the browser
  origin checked against `allowedOrigins` on every request;
- the same requests tunnelled through a relay the server dials out to over a WebSocket, so no port has to
  be opened. The relay stores nothing and serves the editors of all Volmit plugins:
  [VolmLib/editor-relay](https://github.com/VolmitSoftware/VolmLib/tree/master/editor-relay).

Listener, relay client, tokens and pairing are VolmLib's `editor-link`, shared with Animus and Iris. The
documents, images, history and publishes below are Gloss.

`editor-v1.endpoints.json` in this folder holds the routes, scopes, limits and constants as data. Times
are ISO-8601 UTC. Bodies are UTF-8 JSON.

## Document kinds

Document kinds are open slugs. The table is generated from `EditorSyncDocumentKind`, and
`gloss-web/app/test/protocol_kinds_pin_test.dart` fails when the two differ. The plugin sends the same
list, with the `publish:` scope of each kind, in `GET /v1/meta` (`meta.kinds`), so an editor never has to
guess which kinds exist.

| Wire kind | Storage | Layout | Versioned | Singleton id |
|---|---|---|---|---|
| `animation` | `animations` | FOLDER | yes | - |
| `behavior` | `behaviors` | FOLDER | yes | - |
| `bubble-style` | `bubbles` | FOLDER | yes | - |
| `channel` | `channels` | FOLDER | yes | - |
| `connections` | `connections.json` | SINGLE | yes | `ConnectionsDoc.KIND` |
| `container-preview` | `previews` | FOLDER | no | - |
| `damage-indicators` | `damage-indicators` | FOLDER | yes | `default` |
| `emoji` | `emoji` | FOLDER | yes | - |
| `entity-overlays` | `entity-overlays` | FOLDER | yes | `default` |
| `glyph` | `glyphs` | FOLDER | yes | - |
| `hologram` | `holograms` | FOLDER | yes | - |
| `inventory` | `inventories` | FOLDER | yes | - |
| `leaderboard` | `leaderboards` | FOLDER | yes | - |
| `marker` | `markers` | FOLDER | yes | - |
| `menu` | `menus` | TREE | no | - |
| `motd` | `motd.json` | SINGLE | yes | `motd` |
| `nameplate` | `nameplates` | FOLDER | yes | - |
| `names` | `names.json` | SINGLE | yes | `names` |
| `nametag` | `nametags` | FOLDER | yes | - |
| `panel` | `panels` | TREE | yes | - |
| `presets` | `presets.json` | SINGLE | yes | `presets` |
| `real-drops` | `real-drops` | REAL_DROPS | yes | `default` |
| `scoreboard` | `boards` | FOLDER | yes | - |
| `strings` | `strings` | FOLDER | yes | - |
| `surface` | `surfaces` | FOLDER | yes | - |
| `tablist` | `tablist.json` | SINGLE | yes | `tablist` |
| `waypoint` | `waypoints` | FOLDER | yes | - |

A document key is `(kind, id)`. Menu and panel ids are tree ids (`shop/main`), other kinds use flat ids,
and singletons use their fixed id.

## 1. Commands

Root `/gloss editor`, in game or from the console. Optional values are keyed (`key=value`). All four need
`gloss.editor.pair` (section 16).

```none
/gloss editor pair [label=] [scopes=a,b] [folders=a,b] [expires=7d]
/gloss editor status
/gloss editor tokens [page=1]
/gloss editor revoke <token|all>
```

### 1.1 `pair`

| Option | Default | Meaning |
|---|---|---|
| `label=` | none | Name shown by `/gloss editor tokens` and on the pairing card; at most 64 characters |
| `scopes=` | every scope except `publish:commands` | What the token may do (section 6); list fewer to narrow it |
| `folders=` | all folders | Limit the token to documents and images in these folders (section 6.3), such as `folders=shop,lobby` |
| `expires=` | `tokenDays` (7) as days | How long the pairing lasts without use: a number with `d`, `h` or `m`, 1 minute to 365 days. Each use starts it again |

In game the reply is one line with three click targets: **[Open editor]** opens the link, **[Copy]**
copies it, **[Revoke]** puts `/gloss editor revoke tok_...` in the chat box. Revoking before the link is
opened cancels it.

```none
[Gloss]: Link ready. Open it within 10 minutes [Open editor] [Copy] [Revoke]
```

From the console the reply is two lines:

```none
[Gloss]: Link ready. Open it within 10 minutes: https://gloss.volmitsoftware.com/#/pair/GLS1.eyJ2Ijox...
[Gloss]: Scopes read, history, publish:screens, publish:hud, publish:chat, publish:world, publish:players, publish:shared, publish:images; all folders; ends after 7d unused; token tok_Ab3dEf6hIj9kLm2n
```

With `folders=shop,lobby` the second line says `folders shop, lobby` instead of `all folders`.

The link names `127.0.0.1` only for a player on the same computer or when the relay is off. The console
may belong to a hosted server, so its links go over the relay. The listener and the relay connection open
with the first pairing.

Refusals are one red line, and nothing is issued:

| Cause | Line |
|---|---|
| a command block, RCON, a function or anything else that is neither the console nor a player, whatever permission it holds; also for `status`, `tokens` and `revoke` | `Use the local console or a player.` |
| editor disabled | `Editor not running; set [editor] enabled = true in gloss.toml` |
| unknown scope | `Unknown scope x; scopes are read, history, publish:screens, ...` (the full list) |
| `publish:commands` from a player without `gloss.editor.commands` | `publish:commands lets the editor publish documents that run console commands; it needs gloss.editor.commands or the console` |
| bad folder | `folders take folder names such as shop or shop/sub; x is not one` |
| bad expires | `expires takes a number with d, h or m, such as 7d` |
| 64 links waiting | `Too many pairing links are waiting; let some expire or revoke them first` |
| 256 tokens | `Token limit of 256 reached; revoke unused tokens first` |
| listener and relay off | `Nothing can reach this server: enable [editor] listenerEnabled or relayEnabled` |
| relay off, listener not bound | `Nothing can reach this server: the listener failed: <why>` |
| relay off, listener on an address no browser can use | `Nothing can reach this server: set [editor] advertisedUrl = its address in gloss.toml` |

### 1.2 `status`

Two lines from the console. In game one shorter line, with both in the hover of **[Details]**.

```none
[Gloss]: Editor ready | listener 127.0.0.1:9799 (http) 1/64 connections | relay wss://gloss-relay-437930007071.us-central1.run.app registered | 2 tokens, 1 pairing | 1 streams
[Gloss]: Fingerprint sha256:5f0c...e1 | <first problem, if any>
```

```none
[Gloss]: Editor ready | listener :9799 | relay registered | 2 tokens, 1 pairing [Details]
```

- Listener part: `listener <address>:<port> (http|https) n/m connections`, `listener waits for the first
  pairing`, `listener failed`, or `listener off`.
- Relay part: `relay <url>` with `registered`, `connecting` or `unreachable`, or `relay waits for the first
  pairing`, or `relay off`.
- Problems: `listener failed: cannot bind 127.0.0.1:9799 (Address already in use); set [editor] port to a
  free port or listenerEnabled = false. The relay still works`, `no listener or relay; turn one on in
  [editor]`, or `relay unreachable (<why>); the direct listener still works`.

Compare the fingerprint with the one under **Details** on the pairing card.

### 1.3 `tokens`

One line per token, 8 per page:

```none
tok_Ab3dEf6hIj9kLm2n "laptop" | read history publish:screens ... | folders shop | expires 2026-11-20T10:00:00Z | last used 2026-11-13T09:00:00Z | Chrome on macOS | streams 1
```

`folders ...` appears only when the token is limited, `last used never` before the first use, and the
browser name (the pair request's `client`) only when one was sent. With no tokens: `No editor tokens.`

### 1.4 `revoke`

`revoke <token>` or `revoke all` revokes tokens and cancels links not opened yet. Their event streams get
`closing` with reason `token-revoked`, relayed streams close, and requests already queued for the token
are refused without reading or writing anything. Replies: `Revoked 1 token; its connections closed`,
`Revoked 3 tokens; their connections closed`, or `No token tok_x`. The player who made a revoked token
hears `Editor token tok_x (laptop) was revoked by command`, or `by its browser` (section 5). Tab
completion lists `all` and the token ids.

## 2. The link and the one-time code

The link is `<editorUrl>/#/pair/<code>`, with `editorUrl` from `[editor] editorUrl` (default
`https://gloss.volmitsoftware.com`, trailing slash removed).

The code is `GLS1.` followed by base64url (no padding) of one UTF-8 JSON object, fields in this order, at
most 4096 characters in all:

```json
{"v":1,
 "directUrl":"http://127.0.0.1:9799",
 "relayUrl":"wss://gloss-relay-437930007071.us-central1.run.app",
 "fingerprint":"sha256:5f0c...64 hex",
 "serverKey":"<raw 32-byte Ed25519 public key, base64url, 43 chars>",
 "tokenId":"tok_Ab3dEf6hIj9kLm2n",
 "secret":"<32 random bytes, base64url, 43 chars>",
 "expiresAt":"2026-11-13T10:10:00Z",
 "label":"laptop",
 "serverName":"Twin Peaks",
 "scopes":["read","history","publish:screens","publish:hud","publish:chat","publish:world","publish:players","publish:shared","publish:images"],
 "folders":["shop"]}
```

- At least one of `directUrl` and `relayUrl`. `directUrl` is `https://...`, or `http://` only on
  `127.0.0.1` or `localhost`. `relayUrl` is `wss://...`, or `ws://` only on loopback. Either is absent when
  that path is off or a browser cannot reach it (section 8).
- `label` is absent when none was given; `folders` is absent when the token reaches every folder.
- The secret works once, for 10 minutes by the server's clock. The editor shows the time and sends the
  secret whatever the browser's clock says.
- The server keeps only the SHA-256 of the secret, in memory. For an hour after a link would have expired
  it tells whoever sends the right secret what became of it: `pairing-used`, `pairing-revoked` or
  `pairing-expired`. Everyone else, and every browser after a restart, gets `pairing-invalid`.
- The editor reads the code from the fragment, then removes it from the address bar. Its **Pairing link**
  field takes the full link or the bare `GLS1.` code.

## 3. The pairing page

Opening the link shows **Pair Twin Peaks** with these rows:

| Row | Shows |
|---|---|
| **Link** | `Works until 10:10, once` |
| **Allows** | The scopes in plain words (section 6.1) |
| **Folders** | The folders, when the link is limited to some |
| **Remember this browser** | Switch. Off keeps the token in the tab only |
| **Details**, folded | Fingerprint, Direct, Relay, Browser name (sent as `client`), Link name |

**Cancel** and **Pair** stand below. Compare the fingerprint with the one of `/gloss editor status`.

A pairing that ended shows **Pair again**, which opens this page with the command to run, `scopes=` and
`folders=` filled in as they were.

The server name (`hello.serverName`, the code's `serverName`, the pair answer) is `[editor] serverName`
when set; else the MOTD's first line with colour codes removed, unless it is empty or `A Minecraft Server`;
else the server folder's name. Plain text, at most 64 characters, never empty.

## 4. Pairing exchange

The editor sends `GET /v1/hello` with a challenge to the direct address and to the relay at the same time.
The secret goes once, to the first that proves it is the server of the link (section 9.2).

`GET /v1/hello` (no token):

```json
{"protocol":1,"protocols":[1],"fingerprint":"sha256:...","gloss":"3.3.0","platform":"paper","minecraft":"26.3","serverName":"Twin Peaks"}
```

`platform` is `paper`, `folia`, `spigot`, `purpur` or `other`.

`POST /v1/pair` (no token), request at most 4 KiB, `client` optional and at most 128 characters:

```json
{"tokenId":"tok_Ab3dEf6hIj9kLm2n","secret":"<43 chars>","client":"Chrome on macOS"}
```

Answer 200:

```json
{"token":"gls_tok_Ab3dEf6hIj9kLm2n.<43 chars>",
 "tokenId":"tok_Ab3dEf6hIj9kLm2n",
 "scopes":["read","history","publish:screens","publish:hud","publish:chat","publish:world","publish:players","publish:shared","publish:images"],
 "folders":["shop"],
 "expiresAt":"2026-11-20T10:03:12Z",
 "lifetimeSeconds":604800,
 "fingerprint":"sha256:...",
 "counter":0,
 "admin":"0f6c...uuid",
 "serverName":"Twin Peaks"}
```

- `token` is shown once; the server stores only its SHA-256. Format `gls_<tokenId>.<43 base64url chars>`.
  Every other request sends it as `Authorization: Bearer <token>`.
- `folders` is absent when unlimited; `admin` (the player who made the link) is absent when the link came
  from the console.
- `counter` is the last accepted `X-Gloss-Counter` (section 12.1), 0 for a new token.
- Refusals: `401 pairing-used`, `401 pairing-revoked`, `410 pairing-expired`, `401 pairing-invalid`
  (section 2), `403 origin-not-allowed` (direct path),
  `429 rate-limited` (10 attempts per clock minute per address; `retryAfterMillis` is what is left of that
  minute and the message says it: `Too many pairing attempts from this address. Try again in 41 s.`),
  `400 invalid-request`.

## 5. Tokens

- A token lasts `lifetimeSeconds` after its last use: `expires=` when given, else `[editor] tokenDays`
  days. Every authenticated request and every event-stream open moves `expiresAt` to now plus the
  lifetime. The token file is written once the expiry moved by an hour, or by a quarter of the lifetime
  when that is shorter, so a restart loses at most that much.
- The server's clock decides. The editor shows `expiresAt` and sends its token until the server refuses
  it.
- An expired token answers `401 token-expired` and its streams get `closing` reason `token-expired`. A
  revoked one answers `401 token-revoked`. Unknown or malformed: `401 unauthorized`. Expired and revoked
  ids are remembered for a day, then read as `unauthorized`.
- A second pairing of the same browser gets a token of its own. When one of them ends, the editor drops
  only that one and connects with the newer.
- The event stream's `open` frame carries the current expiry.
- At most 256 tokens and 64 waiting links per server.

`GET /v1/token` (any valid token) lets a reloaded tab see what its pairing allows now:

```json
{"tokenId":"tok_...","label":"laptop","scopes":[...],"folders":["shop"],"expiresAt":"...","lifetimeSeconds":604800,"serverName":"Twin Peaks","fingerprint":"sha256:..."}
```

`label` is absent when the link had none, `folders` when the token reaches every folder.

`DELETE /v1/token` ends the token that sends it, the way `/gloss editor revoke` does: its streams get
`closing` with `token-revoked`. It needs no counter and answers `204` without a body, also when the token
was revoked before. **Forget server** sends it once its **Undo** is gone, or when the page closes before.

## 6. Scopes and folders

### 6.1 Scopes

In the order shown everywhere. Plain words are what the pairing card shows.

| Scope | Allows | Plain words |
|---|---|---|
| `read` | the catalog, document bodies, images, meta, notes, the event stream | See documents and images |
| `history` | `GET /v1/history` | See stored versions |
| `publish:screens` | menus, container previews, inventories and flow maps (`panel`) | Publish menus and screens |
| `publish:hud` | scoreboards, tab lists, surfaces, MOTDs and leaderboards | Publish HUD and server list |
| `publish:chat` | chat channels, connections, emoji and bubble styles | Publish chat |
| `publish:world` | holograms, markers, waypoints, damage indicators, real drops and entity overlays | Publish world displays |
| `publish:players` | nameplates and nametags | Publish player labels |
| `publish:shared` | animations, strings, names, glyphs, behaviors and presets | Publish shared resources |
| `publish:images` | uploading images and putting or deleting image paths | Upload and delete images |
| `publish:commands` | publishing a document that runs a console command (section 6.2) | Publish documents that run console commands |

The `publish:` groups match the editor's library groups. The server states each kind's scope in
`meta.kinds[].scope`. Restoring a stored version is a publish of its body and needs that kind's scope.

### 6.2 `publish:commands`

A Gloss action `{"type":"command","source":"server", ...}` runs its command as the console, so a document
that contains one is as good as console access. Behaviors run any command action as whoever fires the
trigger, which may be an operator. A publish needs `publish:commands`, besides the scope of each kind, when
a document it changes does one of these afterwards:

- It has an action that runs a command as the console. In a behavior, or in a preset for behaviors, every
  command action counts.
- It takes such an action from its preset or the defaults. A changed preset changes every document that
  uses it, so a publish of `presets` alone can be refused because of a menu it does not name.
- It gives a value to the console command of another document, directly or through a third one:
  - an `emit` whose handler has a command that reads `args.`;
  - `args` of an `inventory` action, by a name that a command reads as `args.<name>` or `session.<name>`;
  - `setState`, `addState` or the default of a state key that a command reads;
  - `vars`, `setSession`, a prompt, slider, field or tab of a menu, for a variable that a command in a
    behavior reads.
- Its text is no strict JSON, or names a field twice. The check could read such a text differently from
  the server.

It counts even when the commands did not change. Deleting a document never needs the scope, nor does a put
that leaves none of the above. The scope is read when the publish starts to run, so one that was dropped
while it waited no longer counts.

- Without the scope the whole publish is refused after the conflicts are known and before anything is
  written:

  ```json
  {"error":{"code":"scope-missing",
   "message":"This token lacks publish:commands; these documents run commands as the console or from a behavior: behavior grant; these documents give a value to a console command: hologram welcome to behavior grant.",
   "scope":"publish:commands",
   "documents":["behavior grant","hologram welcome"],
   "readBy":{"hologram welcome":"behavior grant"}}}
  ```

  `documents` names them all as `<kind> <id>`. `readBy` is there when one only gives a value, and names the
  document whose command reads it.
- `summary.commands: true` in the catalog marks every document whose publish needs the scope. It can change
  because of another document; the row then comes as a changed one with the same hash.
- Only the console, or a player with `gloss.editor.commands`, may pair it:
  `/gloss editor pair scopes=read,publish:screens,publish:commands`.
- A player who loses `gloss.editor.commands` loses `publish:commands` from their tokens at the next check
  (every 60 seconds); the rest of each token keeps working.

### 6.3 Folders

- A folder is the part of a document id or image path before its last `/`: menu `shop/main` is in `shop`,
  menu `shop/sub/a` in `shop/sub`, image `shop/coin.png` in `shop`. Flat ids (`welcome`) and singletons
  are in no folder.
- A token with `folders=a,b` reaches documents and images whose folder is `a`, `b`, or inside one
  (`a/x`). Flat-id documents and singletons are invisible to it.
- Reads leave invisible entries out (catalog, pages, events, history rows, warnings). Batch reads answer
  them per ref with `folder-denied`. A publish that touches one is refused whole with `403 folder-denied`.
- Folder names are 1 to 8 segments of `[a-z0-9_-]{1,64}` joined by `/`.

## 7. Identity

- `plugins/Gloss/editor/identity.json` holds an Ed25519 key created at first start
  (`{"v":1,"seed","serverKey","fingerprint"}`, owner read and write only). It persists across restarts and
  upgrades. The fingerprint is `sha256:` and the hex SHA-256 of the raw 32-byte public key.
- A damaged file stops the editor with `editor/identity.json is damaged (<why>); delete it and restart to
  create a new editor identity, then pair the editor again`. A new key means a new fingerprint, so every
  browser pairs again.
- `plugins/Gloss/editor/tokens.json` holds the tokens: hashes only, plus label, admin, scopes, folders,
  created, expires, lifetime, last use, counter, client and admin check time. A damaged file is moved to
  `tokens.damaged-<time>.json` beside it with one warning, and every browser pairs again.

## 8. Direct listener

- Base path `/gloss/v1/`, for example `GET http://127.0.0.1:9799/gloss/v1/catalog`.
- The listener binds at the first `/gloss editor pair`, and after that at every start while a token or a
  waiting link exists. It closes a day after the last of them ended.
- `directUrl` in links: `advertisedUrl` when set; else `https://<listenAddress>:<port>` with TLS on a
  concrete address; else the loopback address, `http://127.0.0.1:<port>` or `http://localhost:<port>`,
  for a player on the same computer or with the relay off; else none (relay only).
- Browsers accept plain `http://` only for `127.0.0.1` and `localhost`. To reach the listener from another
  machine, give it a TLS certificate (`tlsCertificate`, `tlsPrivateKey`) or put a TLS proxy in front and
  set `advertisedUrl`.
- A request with an `Origin` header must carry an allowed origin, else `403 origin-not-allowed`. The
  console logs each origin at most once an hour, and at most one line a minute in all: `Editor refused
  origin http://localhost:8800: it is not in [editor] allowedOrigins`.
- CORS: `OPTIONS` answers 204. Allowed origins get `Access-Control-Allow-Origin` (the origin),
  `Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS`, `Access-Control-Allow-Headers:
  Authorization, Content-Type, X-Gloss-Counter, X-Gloss-Challenge, If-None-Match`,
  `Access-Control-Expose-Headers: ETag, Retry-After, X-Gloss-Server-Key, X-Gloss-Proof`, `Access-Control-Max-Age: 600`,
  `Access-Control-Allow-Private-Network: true` and `Vary: Origin`. Any other origin gets the same headers
  on the preflight and on its `403 origin-not-allowed`, so the editor can read the refusal; it never gets
  an answer with data.
- The token and scope are checked from the request head before any body is read. A head is at most
  16 KiB and must arrive within 5 s of its first byte. A body without a valid token (pair and the open
  endpoints) is at most 4 KiB, within 5 s; an authenticated body at most `requestBodyBytes`. Only
  `Content-Length` bodies, no chunked bodies. Idle connections close after 15 s. One address holds at
  most 16 connections (IPv6 counted by /64), `openConnections` in all.
- Bind failure: `Editor listener failed: cannot bind 127.0.0.1:9799 (Address already in use); set [editor]
  port to a free port or listenerEnabled = false. The relay still works`. The server tries again every 30
  seconds.
- Event stream: `GET /gloss/v1/events` upgraded to a WebSocket. The browser's first text frame must be
  `{"type":"auth","token":"gls_..."}` within 10 s. Refusals close with code `4000 + HTTP status` and the
  error code as reason, such as `4401 token-revoked`. The server pings every 30 s.

## 9. Relay tunnel

### 9.1 Connection

- The server connects to `<relayUrl>/agent`, browsers to `<relayUrl>/app`.
- The relay connection opens at the first `/gloss editor pair`, so a server nobody pairs makes no
  outbound connection. After that it opens at every start while a token or a waiting link exists, with no
  delay on the first attempt, and closes a day after the last of them ended, so a browser that was closed
  at that time still hears why. Until the first pairing `status` says `relay waits for the first pairing`.
- Reconnects back off from `relayReconnectMinSeconds` to `relayReconnectMaxSeconds`, doubling, each delay
  drawn from the upper half.
- Registration: the relay sends a `challenge` nonce; the server answers within 10 s with `register`,
  its `serverKey` and an Ed25519 signature over the UTF-8 text `gloss-relay/1 ` followed by the nonce; the
  relay replies `registered` with the fingerprint and routes browsers that subscribe with it to this
  server. A newer registration with the same key replaces the older one.
- The frames are in [relay_frame.dart](https://github.com/VolmitSoftware/VolmLib/blob/master/editor-relay/lib/src/relay_frame.dart).
- Requests arrive as `request` frames with paths under `/v1/...` and are answered with `response` frames.
  A 2xx answer to `GET /v1/events` keeps the stream open with `event` frames until either side sends
  `close`. Events over the relay authenticate with `Authorization`, not the `auth` frame.
- The relay sets `Origin` to the browser's handshake origin, checked against the relay's
  `ALLOWED_APP_ORIGINS` rather than the plugin's `allowedOrigins`, and `X-Forwarded-For` to the browser's
  address. The server checks token, scope, folders and counter exactly as on the direct path.
- Every frame is at most `relayFrameBytes` (1 MiB). A request body over the relay is therefore a little
  under 1 MiB, and an answer that would not fit is refused `413 too-large`; the editor then says so and
  asks for a direct connection or a smaller publish. Pages and batch answers are cut to fit (section 10). At most
  `relayConcurrentRequests` relayed requests run at once; past that the server answers `503 busy`.
- The relay can read what it forwards; there is no end-to-end encryption. Operators who mind run their
  own relay (`relayUrl`) or turn it off (`relayEnabled = false`).
- Console: `Editor relay connecting to <url> as <fingerprint>`, `Editor relay registered <fingerprint> at
  <url>`, and once per outage `Editor relay unreachable at <url>: <why>; retrying in the background`.

### 9.2 Server proof

Before it sends a pairing secret or a token, on either path, the editor sends `GET /v1/hello` with
`X-Gloss-Challenge: <32 random bytes, base64url, 43 chars>`. The server adds `X-Gloss-Server-Key: <its
serverKey>` and `X-Gloss-Proof: <Ed25519 signature, base64url, 86 chars>` over the UTF-8 text
`gloss-editor-proof/1 ` followed by the challenge. The editor requires `sha256(serverKey)` and
`hello.fingerprint` to equal the fingerprint of the link and the signature to verify, else it says "A
different server answered." and sends nothing. The two signature prefixes differ, so neither signature
passes as the other. A challenge of another shape is ignored: the answer then carries no proof.

### 9.3 Path choice

The editor asks both paths at the same time and keeps the first on which the server proved itself and the
event stream's `open` frame arrived. Requests follow the stream.

After a lost connection the first try comes 0.2 to 1 second later, by chance, so the browsers of one server
do not all return at once. Tries then follow every 1 to 5 seconds for a minute, later every 10 to 30
seconds, or every 5 while the tab is in front.

While on the relay with a direct path paired it probes direct after 15 s, 30 s, then every 60 s, and moves
over without going offline. It keeps at most 6 requests in flight (the server allows 8 per token). `429
rate-limited` and `503 busy` carry `retryAfterMillis` and `Retry-After`; the editor waits that long plus
jitter and retries the same request, at most 5 times.

## 10. Endpoints

Base `/gloss/v1` on the direct path, `/v1` inside relay frames. "Counted" requests need
`X-Gloss-Counter` (section 12.1).

| Method and path | Scope | Counted | Section |
|---|---|---|---|
| `GET /v1/hello` | none | no | 4 |
| `POST /v1/pair` | none | no | 4 |
| `GET /v1/token` | any valid token | no | 5 |
| `DELETE /v1/token` | any valid token | no | 5 |
| `GET /v1/catalog?after=` | `read` | no | 10.1 |
| `GET /v1/documents?after=&maxBytes=` | `read` | no | 10.2 |
| `POST /v1/documents/read` | `read` | no | 10.3 |
| `GET /v1/documents/{kind}/{id}` | `read` | no | 10.3 |
| `POST /v1/images/read` | `read` | no | 10.4 |
| `GET /v1/images/{hex}` | `read` | no | 10.4 |
| `POST /v1/images` | `publish:images` | no | 10.5 |
| `GET /v1/meta` | `read` | no | 10.6 |
| `GET /v1/notes` | `read` | no | 10.6 |
| `GET /v1/history?kind=&id=&version=` | `history` | no | 10.7 |
| `POST /v1/changes` | `publish:` per entry | yes | 12 |
| `GET /v1/events` | `read` | no | 11 |

Unknown path: `404 not-found`. A path under another version (`/gloss/v2/...`): `400 unsupported-protocol`.

### 10.1 Catalog: `GET /v1/catalog?after=<cursor>`

Every document and image the token can see: documents first (by kind, then id, code-unit order), then
images (by path). The editor reads it after pairing and after every reconnect.

```json
{"documents":[
   {"kind":"hologram","id":"seed-h005","path":"holograms/seed-h005.json","hash":"sha256:5d1e...","size":812,"revision":4,
    "summary":{"name":"Welcome"}},
   {"kind":"menu","id":"shop/main","path":"menus/shop/main.json","hash":"sha256:...","size":4410,
    "summary":{"name":"Shop","folder":"shop","commands":true}}
 ],
 "images":[{"path":"shop/coin.png","hash":"sha256:9f2c...","size":41234,"mediaType":"image/png","width":64,"height":64}],
 "metaHash":"sha256:aa01...","notesHash":"sha256:bb02...",
 "next":"ZApob2xvZ3JhbQpzZWVkLWgwMDU"}
```

- Document `hash`: `sha256:` of the canonical JSON of the body (canonical form pinned by
  `editor-sync-canonical-v3.json`). Image `hash`: `sha256:` of the raw bytes.
- `size`: UTF-8 bytes of the body. `revision` only for versioned kinds.
- `summary` is always present. `name`: the top-level `name`, `title` or `displayName` with `&x`/`§x`
  codes removed, else the last id segment, at most 80 characters. `folder` when the id has one.
  `commands: true` when a publish of it needs `publish:commands` (section 6.2).
- A page ends at 1000 entries or 512 KiB of entries, whichever comes first (on the relay, never more than
  the frame limit less 16 KiB). `next` is an opaque cursor for `after=`, `null` on the last page. 1,575
  documents and 200 images fit in 2 pages.
- `metaHash` and `notesHash` are on every page; read meta or notes again only when they moved.
- A document file that cannot be read or parsed is left out and named in `notes.warnings`
  (`unreadable|<kind>|<id>||<why>`).

### 10.2 Bodies by page: `GET /v1/documents?after=<cursor>&maxBytes=<n>`

Sequential pages in catalog order.

```json
{"documents":[{"kind":"animation","id":"marquee","hash":"sha256:12ab...","revision":2,"json":"{...exact text...}"}],
 "next":"YW5pbWF0aW9uAG1hcnF1ZWU"}
```

- `maxBytes` defaults to 1 MiB, at most 4 MiB on the direct path; on the relay the page is also cut at
  the frame limit less 16 KiB. A page always holds at least one document. A single body larger than the
  relay limit comes alone and, on the relay, is refused `413 too-large`.
- `json` is the exact text the hash is computed from (canonical form for panels).
- The body is the current one at read time. If its `hash` differs from the catalog the editor holds, a
  `catalog` event for it is on its way.

### 10.3 Batch and single reads

`POST /v1/documents/read`, at most 200 refs, each once:

```json
{"refs":[{"kind":"hologram","id":"seed-h005"},{"kind":"menu","id":"shop/gone"}]}
```

```json
{"documents":[{"kind":"hologram","id":"seed-h005","hash":"sha256:...","revision":4,"json":"{...}","summary":{"name":"Welcome"}}],
 "errors":[{"kind":"menu","id":"shop/gone","code":"not-found","message":"No menu shop/gone."}],
 "remaining":[]}
```

- `errors[].code`: `not-found`, `folder-denied`, `invalid-request` (unknown kind or malformed id),
  `too-large` (larger than the relay frame; read it on the direct path).
- `remaining`: refs left out by the answer budget (1 MiB direct, frame less 16 KiB on the relay); send
  them again.
- Whole-call refusals: `400 invalid-request` (no refs, over 200, a duplicate, an unknown field), 401, 403,
  429, 503.

`GET /v1/documents/{kind}/{id}` returns one entry in the same shape, or `404 not-found` or
`403 folder-denied`. Each `id` segment is URL-encoded; the id may contain `/`.

### 10.4 Image reads

`POST /v1/images/read`, at most 64 hashes:

```json
{"hashes":["sha256:9f2c...","sha256:0ab1..."]}
```

```json
{"images":[{"hash":"sha256:9f2c...","mediaType":"image/png","data":"<base64, no data: prefix>"}],
 "missing":["sha256:0ab1..."],
 "remaining":[]}
```

`missing`: no visible image has that hash now. `remaining`: left out by the answer budget, ask again. One
image is at most 512 KiB raw, so it always fits a relay frame alone.

`GET /v1/images/<64 hex>` answers `{"hash","mediaType","data"}` with `ETag: "<hex>"` and
`Cache-Control: private, max-age=31536000, immutable`. `If-None-Match` gives 304.

### 10.5 Upload: `POST /v1/images`

```json
{"mediaType":"image/png","data":"<base64 of the raw bytes>"}
```

201 for a new image, 200 when it is already staged or on the server:

```json
{"hash":"sha256:9f2c...","size":41234,"mediaType":"image/png","width":64,"height":64}
```

- png, jpeg, gif, webp or bmp. The server checks the magic bytes against `mediaType`. At most 512 KiB,
  4,096 px per side, 16,777,216 px. Refusals: `413 too-large`, `400 invalid-request` (`unsupported image
  type`, `bytes do not match image/png`).
- Uploads are staged in memory for 10 minutes, at most `maxProjectMiB` per server (oldest dropped first),
  until a publish names the hash. Uploads are content-addressed and idempotent, so they are not counted.

### 10.6 Meta and notes

`GET /v1/meta`, with `ETag: "<metaHash>"`; `If-None-Match` gives 304:

```json
{"metaHash":"sha256:aa01...",
 "meta":{"format":"gloss-editor-meta","version":1,
   "kinds":[{"kind":"animation","storage":"animations","layout":"folder","versioned":true,"singletonId":null,"scope":"publish:shared"}],
   "schemas":{"hologram":{"...":"JSON Schema"}},
   "defaults":{"hologram":[{"id":"welcome","json":"{...}"}]}}}
```

`kinds` is every kind this plugin build handles, `layout` one of `folder`, `tree`, `single`, `real-drops`,
with the `publish:` scope it needs. A catalog document whose kind the editor cannot edit is still listed
and kept read-only; the editor never names it in a publish, so it survives untouched.

`GET /v1/notes`, with `ETag: "<notesHash>"`:

```json
{"notesHash":"sha256:bb02...",
 "notes":{"format":"gloss-editor-notes","version":1,
   "warnings":["schema-skipped|hologram|old||declares an unsupported schemaVersion","Referenced menu is not loaded: shop/x"],
   "history":[{"kind":"holograms","id":"seed-h005","version":1731450000000,"source":"watchdog","bytes":812}]}}
```

Warnings use the `code|kind|id|pointer|message` shape; a string without a pipe is a plain sentence.
History rows are at most 20 per document and 2,000 in all. Both are filtered by the token's folders.

### 10.7 History: `GET /v1/history?kind=<collection>&id=<id>&version=<n>`

`kind` is the history row's `kind` (the collection, as in `notes.history`). Answers at once:

```json
{"kind":"holograms","id":"seed-h005","version":1731450000000,"found":true,"json":"{...}"}
```

`found:false` and `json:null` when the server no longer keeps that version.

## 11. Events: `GET /v1/events`

The editor opens the stream right after the catalog read and keeps it open. Direct: a WebSocket with the
`auth` frame (section 8). Relay: a `request` frame with `Authorization` (section 9.1). Each frame is one
JSON object.

- `open`, the first frame once the stream is accepted:
  `{"type":"open","tokenId":"tok_...","expiresAt":"...","scopes":[...],"metaHash":"...","notesHash":"..."}`.
- `catalog`, whenever documents or images change, whatever changed them:

  ```json
  {"type":"catalog",
   "documents":[{"kind":"hologram","id":"seed-h005","path":"holograms/seed-h005.json","hash":"sha256:...","size":830,"revision":5,"summary":{"name":"Welcome"},"source":"server"}],
   "deleted":[{"kind":"menu","id":"shop/old","source":"file"}],
   "images":[{"path":"shop/coin.png","hash":"sha256:...","size":41234,"mediaType":"image/png","width":64,"height":64,"source":"editor"}],
   "removedImages":[{"path":"shop/old.png","source":"file"}],
   "metaHash":"sha256:...","notesHash":"sha256:..."}
  ```

  `documents` and `images` hold new versions (catalog entry shape plus `source`); `deleted` and
  `removedImages` hold removals. Any list may be empty or absent. `metaHash` and `notesHash` appear when
  they moved. `source` is `editor` (a publish through this API), `server` (Gloss wrote it: commands,
  menus, hotload, history restore, pack installs, imports) or `file` (changed on disk outside Gloss).
  It is decided per entry: `server` when Gloss wrote that file or its folder in the last 3 seconds.
  Entries outside the token's folders are left out.
- `change`, after every publish that wrote something: `{"type":"change","result":<the publish answer>}`,
  sent before the `catalog` frame for the same documents.
- `closing`, then the stream closes: `{"type":"closing","reason":"..."}` with reason `token-revoked`,
  `token-expired`, `server-stopping` (a restart is likely; reconnect fast) or `limit` (the stream fell 256
  frames behind; reconnect and read the catalog again).

Timing: Gloss's own writes (commands, publishes, hotload of its own files) reach open streams within about
250 ms; the catalog refreshes 50 ms after the last write notice. Files changed by hand come from the
platform's file events (Linux, Windows), so they arrive within about 100 ms and nothing runs while nothing
changes. Where the JDK has no file events (macOS), the server compares file sizes and times once a second
while a stream is open, so they arrive within about 1 s. Either way only changed files are read and hashed,
and reads never wait for a refresh or for the notes, which are built on their own thread.

Pacing: at most `eventFramesPerSecond` frames a second per stream. Queued changes merge per document (a
newer version replaces an older queued one; a delete replaces a version and the other way round). One
`catalog` frame holds at most 48 KiB of entries, so a burst touching 1,575 files sends about 8 frames.

## 12. Publish: `POST /v1/changes`

```json
{"idempotencyKey":"pub_4kB2f0Qx9w1mZr8c",
 "documents":[
   {"op":"put","kind":"hologram","id":"seed-h005","baseHash":"sha256:5d1e...","json":"{\"schemaVersion\":1,\"revision\":4,...}"},
   {"op":"put","kind":"hologram","id":"brand-new","baseHash":null,"json":"{\"schemaVersion\":1,\"revision\":1,...}"},
   {"op":"delete","kind":"menu","id":"shop/m0002","baseHash":"sha256:0c3d..."}],
 "images":[
   {"op":"put","path":"shop/new.png","baseHash":null,"hash":"sha256:9f2c...","mediaType":"image/png"},
   {"op":"delete","path":"shop/old.png","baseHash":"sha256:4e4e..."}]}
```

- `idempotencyKey`: `[A-Za-z0-9_-]{16,64}`, new per publish. Sending the same key again returns the
  first answer without applying anything, for 24 hours, 256 newer publishes or until a restart.
- Each key appears at most once. `baseHash` is the catalog hash the editor last saw, `null` for a create.
- Versioned kinds: `json.revision` equals the revision the editor last saw; a create uses 1. The server
  bumps revisions when it applies.
- Image puts name a hash uploaded with `POST /v1/images` or already on the server, else
  `400 invalid-request` with `missing`.
- Anything the changeset does not mention is untouched. Deletes are always explicit. Kinds the editor
  cannot edit are never named.
- Scopes are checked for the whole call before anything is read: each document entry needs its kind's
  `publish:` scope and each image entry `publish:images`. Every entry must be inside the token's folders.
  `publish:commands` (section 6.2) is checked last, on the documents as they would stand. Refusals are
  `403 scope-missing` or `403 folder-denied` and write nothing.
- At most 2,000 document entries and 4,096 image entries, and the body within `requestBodyBytes` on the
  direct path or one relay frame. The editor splits a larger changeset into several publishes, images
  first.
- Publishes run one at a time; a second one waits for the first.
- A publish deleting more than 25 documents and images, and more than 20 percent of those the token
  reaches, is refused with `428 confirm-deletes` and writes nothing, unless the body carries
  `"confirmDeletes": <that count>`. Deletions the token published in the last 10 minutes count too. The error carries `deletes` (the count) and `total` (what the token
  reaches), and the message says it: `Publishing would delete 30 of the 45 documents and images on this
  server. Nothing was published.` The editor asks, then sends the same publish with `confirmDeletes`.
- Every document a publish deletes is also kept in history (source `editor:<changeId>`), so
  `/gloss history` can restore it after its publish backup is pruned.

Answer 200, whatever the outcome:

```json
{"changeId":"chg_7f3c...","idempotencyKey":"pub_4kB2f0Qx9w1mZr8c",
 "status":"applied",
 "message":"Published 2 changes; 1 kept the server copy: seed-h018.",
 "conflicts":[{"kind":"hologram","id":"seed-h018","name":"seed-h018","reason":"changed"},
              {"kind":"image","id":"shop/coin.png","name":"shop/coin.png","reason":"changed"}],
 "documents":[{"kind":"hologram","id":"seed-h005","path":"holograms/seed-h005.json","hash":"sha256:e9e9...","size":840,"revision":5,"summary":{"name":"Welcome"}}],
 "deleted":[{"kind":"menu","id":"shop/m0002"}],
 "images":[{"path":"shop/new.png","hash":"sha256:9f2c...","size":41234,"mediaType":"image/png","width":64,"height":64}],
 "removedImages":[{"path":"shop/old.png"}]}
```

- `status`: `applied` (at least one change landed; entries in `conflicts` did not), `conflict` (nothing
  landed because every change conflicted), or `rejected` (nothing landed because the changeset is
  invalid; `message` names the document and the reason, such as `hologram seed-h005: line 3 must be
  text`).
- `conflicts[].reason`: `changed` (the server copy differs from `baseHash`), `deleted` (the server deleted
  it), `exists` (a create whose key now exists). Images use `kind: "image"` with the path as `id`, and
  conflict per path. A put whose body equals what the server already holds counts as landed, so a retry
  after a restart is safe.
- `documents`, `deleted`, `images` and `removedImages` are the catalog delta of the apply, revision bumps
  included. The editor replaces exactly those entries and keeps its own version of each conflicted key as
  a draft next to the server copy.
- The console logs one INFO line per publish, such as `Web editor publish by tok_x (laptop): Published 2
  changes; 1 kept the server copy: seed-h018.`; holders of `gloss.editor.notify` see it in chat.

### 12.1 `X-Gloss-Counter`

Every counted request carries an integer greater than every earlier one for the token. The server stores
it before the request runs, so a relay cannot replay a publish. The pair answer gives the starting value
(`counter`). Missing or not an integer: `400 invalid-request`. Not greater: `409 counter-replayed` with
the current value in `error.counter`; the editor sets its counter above it and retries once.

## 13. Errors

Every refusal is an HTTP status plus:

```json
{"error":{"code":"scope-missing","message":"This token lacks publish:world.","retryAfterMillis":250}}
```

`retryAfterMillis` (with `Retry-After` in whole seconds) appears only on `rate-limited` and `busy`. Extra
fields: `counter` on `counter-replayed`, `deletes` and `total` on `confirm-deletes`, `missing` (image
hashes) on `invalid-request`, `scope` on
`scope-missing` (and `documents` and `readBy` for `publish:commands`, section 6.2), `folders` on
`folder-denied`.

| HTTP | Code | When |
|---|---|---|
| 400 | `invalid-request` | Malformed request, missing counter, or image hashes not uploaded (`missing`) |
| 400 | `unsupported-protocol` | A path under another API version |
| 401 | `pairing-invalid` | The server does not know the link |
| 401 | `pairing-used` | The link paired a browser before |
| 401 | `pairing-revoked` | The link was revoked before it was opened |
| 401 | `unauthorized` | Token missing, malformed or unknown |
| 401 | `token-expired` | The token went unused past its lifetime |
| 401 | `token-revoked` | `/gloss editor revoke`, `DELETE /v1/token`, or the player who made it lost `gloss.editor.pair` |
| 403 | `origin-not-allowed` | Direct path: the browser origin is not in `allowedOrigins` |
| 403 | `scope-missing` | The token lacks a scope (`error.scope`) |
| 403 | `folder-denied` | The entry is outside the token's folders (`error.folders`) |
| 404 | `not-found` | No such document, image or route |
| 409 | `counter-replayed` | `X-Gloss-Counter` not greater than the last one (`error.counter`) |
| 410 | `pairing-expired` | The link is older than 10 minutes |
| 428 | `confirm-deletes` | A publish deletes more than 25 and more than 20 percent without `confirmDeletes` naming the count (`error.deletes`, `error.total`) |
| 413 | `too-large` | A body or answer over a limit, including the relay frame |
| 429 | `rate-limited` | Over `requestsPerSecond`, `concurrentRequestsPerToken` or `pairAttemptsPerMinute` |
| 500 | `internal` | Server bug, logged once with a stack trace |
| 503 | `busy` | The file lane or `relayConcurrentRequests` is full |
| 503 | `server-offline` | Relay: the server is not connected |
| 504 | `timeout` | Relay: no answer within 10 s |

When a browser cannot use a link, the player who made it (and holders of `gloss.editor.notify`) see
`<player>'s editor could not pair: ` followed by one of

- `origin <origin> is not in allowedOrigins`
- `the link expired; make a new one`
- `the link was revoked after losing gloss.editor.pair`
- `the relay <url> is unreachable`, for a link without a direct address, after 15 s

The console logs `Editor pairing tok_x failed: the link expired before it was opened; run /gloss editor
pair again` once per link, and `Editor pairing from <address> failed: the link was already used`, `was
revoked` or `is unknown` once a minute per address.

## 14. Limits

Defaults, with the `[editor]` key in brackets.

| Limit | Value |
|---|---|
| Link | 10 minutes, once; 64 waiting; 256 tokens |
| Requests per token | 20 per second, bursts of 40 [`requestsPerSecond`]; 8 at once [`concurrentRequestsPerToken`] |
| Pair attempts | 10 per minute per address [`pairAttemptsPerMinute`]; failed event-stream authentication counts too |
| Connections | 64 [`openConnections`], 16 per address |
| Direct bodies | 4 KiB without a token; 4 MiB with one [`requestBodyBytes`] |
| Relay frames | 1 MiB [`relayFrameBytes`]; 64 relayed requests at once [`relayConcurrentRequests`] |
| Catalog page | 1000 entries or 512 KiB |
| Body page | `maxBytes` 1 MiB default, 4 MiB most (relay: frame less 16 KiB) |
| Batch reads | 200 refs, 64 image hashes; answer 1 MiB direct, frame less 16 KiB on the relay |
| Documents | 20,000; one body 2 MiB |
| Images | 4,096; one image 512 KiB, 4,096 px a side, 16,777,216 px; staged uploads 10 minutes, 64 MiB [`maxProjectMiB`] |
| Publish | 2,000 document and 4,096 image entries; more than 25 and 20 percent deletions need `confirmDeletes` |
| Events | 20 frames a second [`eventFramesPerSecond`], 48 KiB of entries a frame, 256 frames queued |

## 15. Restarts

- Stopping: every stream gets `closing` with `server-stopping`, the relay connection closes normally, and
  the relay tells subscribed browsers `status` `online:false`.
- Starting: with a token or a waiting link the listener binds and the relay client connects while Gloss
  enables, and the relay pushes `status` `online:true`. The editor tries again as after any other loss
  (section 9.3).
- On reconnect the editor reads the catalog again and the bodies whose hash moved; drafts stay. Tokens,
  identity and fingerprint survive a restart. Links not opened yet do not (section 2).
- Relay restarts: a relay that stops, or that a newer version replaces, closes every server and browser
  connection with 1001 (going away). Servers dial again within `relayReconnectMinSeconds`. The server pings the relay
  after 10 s of silence and dials again after 30 s without any frame, ping or pong, so a relay that
  vanished without closing the socket is left in about 30 s.

## 16. Permissions

| Node | Default | Grants |
|---|---|---|
| `gloss.editor` | op | Parent of the three below; `gloss.*` includes it |
| `gloss.editor.pair` | op | `/gloss editor pair`, `status`, `tokens` and `revoke` |
| `gloss.editor.commands` | op | Pairing `publish:commands` in game (the console always may) |
| `gloss.editor.notify` | op | Chat notices: pairings, publishes, revocations and failed pairings |

- A token a player made is revoked once that player no longer holds `gloss.editor.pair`, and so is a link
  nobody opened yet. The server checks every 60 seconds, online or offline. For an offline player it asks
  LuckPerms, else Vault's permission provider, about the node and `gloss.editor`, and falls back to the
  operator list and the node's default for what they leave unset. A node LuckPerms denies ends the pairing
  even for an operator. When the server cannot tell (another permission plugin runs and Vault is missing),
  the token keeps working for at most 7 days after the last confirmation, then it is revoked and the player
  pairs again.
- Losing `gloss.editor.commands` drops only `publish:commands` from a token, and revokes a waiting link
  that carries it.
- Console-made tokens belong to no player and are never revoked by this check.

## 17. Config

`[editor]` in gloss.toml. Every key hotloads when the file is saved: `enabled` opens or closes the whole
editor, a bind key (`listenerEnabled`, `listenAddress`, `port`, `tlsCertificate`, `tlsPrivateKey`,
`openConnections`) restarts only the listener, a relay key restarts only the relay client, and everything
else applies to the next request. Paired browsers stay paired.

```toml
[editor]
enabled = true
serverName = ""
editorUrl = "https://gloss.volmitsoftware.com"
listenerEnabled = true
listenAddress = "127.0.0.1"
port = 9799
advertisedUrl = ""
trustedProxies = []
tlsCertificate = ""
tlsPrivateKey = ""
allowedOrigins = ["https://gloss.volmitsoftware.com", "https://gloss-editor.web.app", "https://gloss-editor.firebaseapp.com"]
tokenDays = 7
requestBodyBytes = 4194304
concurrentRequestsPerToken = 8
requestsPerSecond = 20
pairAttemptsPerMinute = 10
openConnections = 64
eventFramesPerSecond = 20
maxProjectMiB = 64
relayEnabled = true
relayUrl = "wss://gloss-relay-437930007071.us-central1.run.app"
relayReconnectMinSeconds = 1
relayReconnectMaxSeconds = 60
relayFrameBytes = 1048576
relayConcurrentRequests = 64
```

| Key | Meaning |
|---|---|
| `enabled` | The whole editor API, listener and relay |
| `serverName` | Name on the pairing card and in `hello`; empty falls back to the MOTD, then the server folder (section 3) |
| `editorUrl` | Where pairing links open |
| `listenerEnabled` | The plugin's own HTTP listener, opened with the first pairing |
| `listenAddress` | Plain HTTP only on loopback; any other address needs TLS |
| `port` | Listener port; 0 picks a free one and links carry the bound port |
| `advertisedUrl` | The `https://` address a TLS proxy in front of the loopback listener answers on; links carry it as `directUrl` |
| `trustedProxies` | IP addresses of proxies in front of the listener; a request from one is rate-limited under the client address it names in `X-Forwarded-For`, and its connections count only toward `openConnections` |
| `tlsCertificate`, `tlsPrivateKey` | PEM files, relative to the Gloss folder, for HTTPS on a non-loopback `listenAddress` |
| `allowedOrigins` | Exact browser origins accepted on the direct path; `http://` only on loopback; at most 32 |
| `tokenDays` | Days a pairing lasts after its last use when `pair` has no `expires=`, 1 to 365 |
| `requestBodyBytes` | Largest authenticated body on the direct path |
| `concurrentRequestsPerToken` | Requests one token runs at once |
| `requestsPerSecond` | Requests per second per token |
| `pairAttemptsPerMinute` | Pair attempts per minute per address |
| `openConnections` | Listener connections in all |
| `eventFramesPerSecond` | Event frames per second per stream |
| `maxProjectMiB` | Image uploads staged in memory per server until a publish names them |
| `relayEnabled` | Dial out to the relay, from the first pairing on |
| `relayUrl` | `wss://host[:port][/path]`, `ws://` only on loopback |
| `relayReconnectMinSeconds`, `relayReconnectMaxSeconds` | Relay reconnect backoff bounds |
| `relayFrameBytes` | Largest relay frame; keep it equal to the relay's `MAX_FRAME_BYTES` |
| `relayConcurrentRequests` | Relayed requests the server runs at once |

The HoloUi importer maps `builderUrl` to `editorUrl` and
`editorSyncMaxProjectMiB` to `maxProjectMiB`, and skips the other `editorSync*` keys.

## 18. Fixtures

`fixtures/api/` holds one golden message per route. `EditorFixturesTest` writes them from real answers of
the plugin, and the editor's tests read them. `fixtures/relay-handshake.json` pins the signature of the
relay registration. The goldens of the relay's frames lie with the relay.
