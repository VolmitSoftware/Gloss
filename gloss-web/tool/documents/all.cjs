// One document of every kind in one workspace.
const {greeting: hello, attic, brewing, draft, ...shared} = require('./containers.cjs');

module.exports = {...shared, hello: [hello[0], hello[1], 'Hello'], ...require('./hud.cjs'), ...require('./world.cjs')};
