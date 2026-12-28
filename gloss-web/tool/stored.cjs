// Documents that the browser holds before the page opens, and their files as
// it keeps them after a change. A document is `name: [kind, json, title]`; it
// has its name as title unless it says another one.
//   const market = stored({sign: ['hologram', {...}]});
//   await open({at: market.address('sign'), storage: market.storage('sign')});
//   await market.holds(page, 'Undo', 'sign', 'lines/0', 'Welcome');
const {fault} = require('./look.cjs');

const workspaceId = '9a381063-dfbb-4378-a923-95ae12b8843c';
const text = value => JSON.stringify(value);
// What stands at a path such as `on/1/do`.
const at = (value, path) => path.split('/').reduce((inside, key) => inside?.[key], value);

// Waits until `read` answers something that `passes`, and says what it was
// instead.
async function settles(page, where, read, passes, says) {
  let last;
  for (let time = 0; time < 50; time++) {
    last = await read();
    if (last !== undefined && passes(last)) return true;
    await page.waitForTimeout(100);
  }
  fault(where, says(last));
  return false;
}

function stored(documents) {
  const names = Object.keys(documents);
  const idOf = name => {
    if (!names.includes(name)) throw new Error(`No document "${name}"`);
    return `00000000-0000-4000-8000-000000000${String(names.indexOf(name) + 100)}`;
  };

  const storage = (active = names[0], more = {}) => ({
    'gloss.migrated.v1': '1', 'gloss.mode': 'advanced',
    'gloss.workspace.v2': text({
      schemaVersion: 2, workspaceId, folders: [], activeDocumentId: idOf(active), revision: 1,
      documents: names.map(name => {
        const [kind, json, title = name] = documents[name];
        return {
          id: idOf(name), title, runtimeId: title.toLowerCase().replaceAll(' ', '-'), json: JSON.stringify(json, null, 2),
          updatedAt: 1766000000000, kind, folderId: null,
        };
      }),
    }),
    ...more,
  });

  const file = (page, name) => page.evaluate(async id => {
    const done = request => new Promise((resolve, reject) => {
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
    const database = await done(indexedDB.open('gloss.editor'));
    try {
      const record = await done(database.transaction('workspace-records').objectStore('workspace-records').get(`gloss.workspace.v2#doc:${id}`));
      return record && JSON.parse(JSON.parse(record).json);
    } finally {
      database.close();
    }
  }, idOf(name));

  // The file is written a moment after a change.
  const becomes = (page, where, name, passes, says) => settles(page, where, () => file(page, name), passes, says);
  const holds = (page, where, name, path, value) => becomes(page, where, name, now => text(at(now, path)) === text(value),
    now => `${path} is ${text(at(now, path))} instead of ${text(value)}`);

  // The parts of the file that nobody touched.
  async function keeps(page, where, name, paths) {
    const now = await file(page, name), before = documents[name][1];
    for (const path of paths) {
      if (text(at(now, path)) !== text(at(before, path))) fault(where, `${path} was ${text(at(before, path))} and is ${text(at(now, path))}`);
    }
  }

  return {address: name => `/workspace/${workspaceId}/document/${idOf(name)}`, becomes, documents, file, holds, idOf, keeps, names, storage};
}

module.exports = {at, settles, stored, text};
