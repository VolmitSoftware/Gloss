// A Gloss server that answers inside the check, without a port: the answers go
// through `api` and `socket` of page.cjs, directly or as a relay passes them.
//   const server = glossServer({hologram: {welcome: {...}}});
//   await open({api: server.api, socket: server.socket});
//   the page opens /pair/<server.code>
//   server.link({relay: true, folders: ['shop']})  the code of another link
//   server.edit('hologram', 'welcome', {...});  somebody else saves it
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const fixture = name => JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../schema/editor/fixtures/api', `${name}.json`), 'utf8'));
const address = 'https://play.example.net', relayAddress = 'wss://relay.example.net';
const canonical = value => JSON.stringify(value, (_, one) => one && typeof one === 'object' && !Array.isArray(one)
  ? Object.fromEntries(Object.entries(one).sort(([a], [b]) => a < b ? -1 : 1)) : one);
const sha256 = bytes => `sha256:${crypto.createHash('sha256').update(bytes).digest('hex')}`;
const hashOf = json => sha256(canonical(JSON.parse(json)));
const later = days => new Date(Date.now() + days * 86400000).toISOString().replace(/\.\d+/, '');

function glossServer(documents) {
  const {payload} = fixture('pairing-code');
  const {meta, metaHash} = fixture('meta-response');
  const held = new Map(), streams = new Set(), relays = new Set(), published = [];
  // Links and tokens by the id that both carry.
  const links = new Map(), tokens = new Map();
  const silent = new Set();

  const {privateKey, publicKey} = crypto.generateKeyPairSync('ed25519');
  const serverKey = publicKey.export({format: 'jwk'}).x;
  const fingerprint = sha256(Buffer.from(serverKey, 'base64url'));
  const proof = challenge => ({
    'X-Gloss-Server-Key': serverKey,
    'X-Gloss-Proof': crypto.sign(null, Buffer.from(`gloss-editor-proof/1 ${challenge}`), privateKey).toString('base64url'),
    'access-control-expose-headers': 'X-Gloss-Server-Key, X-Gloss-Proof',
  });

  const put = (kind, id, json) => {
    const body = JSON.parse(json);
    const {storage, layout, versioned} = meta.kinds.find(one => one.kind === kind);
    const one = {
      kind, id, path: layout === 'single' ? storage : `${storage}/${id}.json`, hash: hashOf(json), size: Buffer.byteLength(json),
      ...versioned ? {revision: body.revision} : {}, summary: {name: id.split('/').pop()}, json,
    };
    held.set(`${kind} ${id}`, one);
    return one;
  };
  for (const [kind, all] of Object.entries(documents)) for (const [id, body] of Object.entries(all)) put(kind, id, JSON.stringify(body, null, 2));

  const entry = ({json, ...rest}) => rest;
  const body = ({path, size, ...rest}) => rest;
  const notes = {format: 'gloss-editor-notes', version: 1, warnings: [], history: [...held.values()].slice(0, 1).map(one => ({
    kind: one.path.split('/')[0], id: one.id, version: 1766000000000, source: 'editor', bytes: one.size,
  }))};
  const notesHash = hashOf(JSON.stringify(notes));
  const tell = event => streams.forEach(one => one.send(event));

  function change({idempotencyKey, documents: changes = []}) {
    const conflicts = [], written = [], deleted = [];
    for (const {op, kind, id, baseHash, json} of changes) {
      const now = held.get(`${kind} ${id}`);
      if ((now?.hash ?? null) !== (baseHash ?? null)) {
        conflicts.push({kind, id, name: id, reason: now ? 'changed' : 'deleted'});
      } else if (op === 'delete') {
        held.delete(`${kind} ${id}`);
        deleted.push({kind, id});
      } else {
        const next = JSON.parse(json);
        if (now?.revision) next.revision = now.revision + 1;
        written.push(put(kind, id, JSON.stringify(next, null, 2)));
      }
    }
    const answer = {
      changeId: `chg_${crypto.randomBytes(8).toString('hex')}`, idempotencyKey, status: written.length + deleted.length ? 'applied' : 'conflict',
      message: '', conflicts, documents: written.map(entry), deleted, images: [], removedImages: [],
    };
    published.push(...written.map(one => `${one.kind} ${one.id}`), ...deleted.map(one => `${one.kind} ${one.id}`));
    if (written.length + deleted.length) tell({type: 'change', result: answer});
    return answer;
  }

  function link({direct = true, relay = false, folders, scopes = payload.scopes, label, minutes = 10} = {}) {
    const tokenId = `tok_${crypto.randomBytes(12).toString('base64url')}`, secret = crypto.randomBytes(32).toString('base64url');
    links.set(tokenId, {secret, folders, scopes, label, over: minutes > 0 ? null : 'pairing-expired'});
    return `GLS1.${Buffer.from(JSON.stringify({
      ...payload, fingerprint, serverKey, tokenId, secret, label, folders, scopes, expiresAt: later(minutes / 1440),
      directUrl: direct ? address : undefined, relayUrl: relay ? relayAddress : undefined,
    })).toString('base64url')}`;
  }

  const refused = (code, status = 401) => ({status, json: {error: {code, message: code}}});

  function pair({tokenId, secret, client}) {
    const one = links.get(tokenId);
    if (one?.secret !== secret) return refused('pairing-invalid');
    if (one.over) return refused(one.over, one.over === 'pairing-expired' ? 410 : 401);
    one.over = 'pairing-used';
    const token = `gls_${tokenId}.${crypto.randomBytes(32).toString('base64url')}`;
    const {folders, scopes, label} = one;
    tokens.set(token, {tokenId, folders, scopes, label, client, over: null});
    return {json: {...fixture('pair-response'), token, tokenId, scopes, folders, fingerprint, expiresAt: later(7)}};
  }

  // Ends pairings the way a revoke or an expiry does.
  function end(reason = 'token-revoked', all = [...tokens.values()]) {
    for (const token of all) token.over = reason;
    for (const one of [...streams]) if (one.token.over) one.end({type: 'closing', reason});
  }

  const tokenOf = authorization => tokens.get((authorization ?? '').replace(/^Bearer /, ''));

  function answer(method, target, headers, sent) {
    const url = new URL(target, address), route = `${method} ${url.pathname.replace('/v1/', '')}`;
    const challenge = headers['x-gloss-challenge'];
    if (route === 'GET hello') return {json: {...fixture('hello-response'), fingerprint}, headers: challenge ? proof(challenge) : {}};
    if (route === 'POST pair') return pair(sent);
    const token = tokenOf(headers.authorization);
    if (!token) return refused('unauthorized');
    if (route === 'DELETE token') {
      end('token-revoked', [token]);
      return {status: 204};
    }
    if (token.over) return refused(token.over);
    const all = [...held.values()];
    const json = {
      'GET token': () => ({
        ...fixture('token-response'), tokenId: token.tokenId, label: token.label, scopes: token.scopes, folders: token.folders, fingerprint, expiresAt: later(7),
      }),
      'GET catalog': () => ({documents: all.map(entry), images: [], metaHash, notesHash, next: null}),
      'GET documents': () => ({documents: all.map(body), next: null}),
      'POST documents/read': () => {
        const found = sent.refs.map(({kind, id}) => [kind, id, held.get(`${kind} ${id}`)]);
        return {
          documents: found.filter(([, , one]) => one).map(([, , one]) => body(one)), remaining: [],
          errors: found.filter(([, , one]) => !one).map(([kind, id]) => ({kind, id, code: 'not-found', message: `No ${kind} ${id}.`})),
        };
      },
      'POST images/read': () => ({images: [], errors: [], remaining: []}),
      'GET meta': () => ({metaHash, meta}),
      'GET notes': () => ({notesHash, notes}),
      'GET history': () => {
        const {kind, id, version} = Object.fromEntries(url.searchParams);
        const one = all.find(one => one.id === id && (one.kind === kind || one.path.startsWith(`${kind}/`)));
        return {kind, id, version: Number(version), found: one !== undefined, json: one?.json};
      },
      'POST changes': () => change(sent),
    }[route]?.();
    return json ? {json} : refused('not-found', 404);
  }

  function api(url, request) {
    if (url.origin !== address || silent.has('direct')) return null;
    return answer(request.method(), url.href.replace('/gloss/v1/', '/v1/'), request.headers(), request.postData() && request.postDataJSON());
  }

  function stream(token, send, close) {
    const one = {
      token, send,
      end(last) {
        if (last) send(last);
        streams.delete(one);
        close();
      },
    };
    streams.add(one);
    send({...fixture('event-open'), tokenId: token.tokenId, scopes: token.scopes, expiresAt: later(7), metaHash, notesHash});
    return one;
  }

  function socket(one) {
    const {host, pathname} = new URL(one.url());
    if (host === new URL(relayAddress).host && pathname === '/app' && !silent.has('relay')) return relay(one);
    if (pathname !== '/gloss/v1/events' || silent.has('direct')) return one.close();
    let open;
    one.onMessage(text => {
      const token = tokens.get(JSON.parse(text).token);
      if (!token || token.over) return one.close({code: 4401, reason: token?.over ?? 'unauthorized'});
      open = stream(token, event => one.send(JSON.stringify(event)), () => one.close());
      open.way = 'direct';
    });
    one.onClose(() => streams.delete(open));
  }

  // The relay: one socket for the page, each message with the number of its
  // request.
  function relay(one) {
    const open = new Map(), send = frame => one.send(JSON.stringify(frame));
    relays.add(one);
    one.onMessage(text => {
      const {type, id, method, path, headers = {}, body: sent} = JSON.parse(text);
      if (type === 'subscribe') send({type: 'subscribed', fingerprint, online: true});
      if (type === 'close') streams.delete(open.get(id));
      if (type !== 'request') return;
      const lower = Object.fromEntries(Object.entries(headers).map(([name, value]) => [name.toLowerCase(), value]));
      if (path !== '/v1/events') {
        const {status = 200, json, headers: given} = answer(method, path, lower, sent);
        return send({type: 'response', id, status, headers: given, body: json});
      }
      const token = tokenOf(lower.authorization);
      if (!token || token.over) return send({type: 'response', id, status: 401, body: refused(token?.over ?? 'unauthorized').json});
      send({type: 'response', id, status: 200});
      open.set(id, stream(token, event => send({type: 'event', id, event}), () => send({type: 'close', id})));
    });
    one.onClose(() => {
      relays.delete(one);
      open.forEach(each => streams.delete(each));
    });
  }

  return {
    api, code: link(), end, link, published, socket, tokens,
    json: (kind, id) => JSON.parse(held.get(`${kind} ${id}`).json),
    edit(kind, id, json) {
      const revision = (held.get(`${kind} ${id}`)?.revision ?? 0) + 1;
      tell({type: 'catalog', documents: [{...entry(put(kind, id, JSON.stringify({...json, revision}, null, 2))), source: 'server'}]});
    },
    // The server stops answering, on one way or on both, and with false it is
    // back.
    leave(gone = true, ways = ['direct', 'relay']) {
      for (const way of ways) gone ? silent.add(way) : silent.delete(way);
      if (silent.has('direct')) for (const one of [...streams]) if (one.way === 'direct') one.end();
      if (silent.has('relay')) for (const one of [...relays]) one.close();
    },
  };
}

module.exports = {glossServer};
