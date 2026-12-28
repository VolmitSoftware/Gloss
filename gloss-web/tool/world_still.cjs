// Draws web/web/assets/mc/<version>/world_still.jpg, which stands for the world
// where a page cannot draw it. Run it after extract_minecraft_world_assets.dart.
//   node tool/world_still.cjs [folder of the pack]
const {execFileSync} = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const {chromium} = require(process.env.PLAYWRIGHT_MODULE
  || '/opt/homebrew/lib/node_modules/@playwright/cli/node_modules/playwright');
const web = path.resolve(__dirname, '../web');
const site = path.join(web, 'web');
const types = {'.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png'};

async function main() {
  const pack = path.resolve(process.argv[2] || path.join(site, 'assets/mc/26.4'));
  const work = fs.mkdtempSync(path.join(os.tmpdir(), 'world-still-'));
  const script = path.join(work, 'world_still.js');
  execFileSync('dart', ['compile', 'js', '-O1', '--no-source-maps', 'tool/world_still.dart', '-o', script], {cwd: web});
  const browser = await chromium.launch({headless: true, args: ['--mute-audio', '--use-angle=swiftshader', '--enable-unsafe-swiftshader']});
  try {
    const page = await browser.newPage();
    page.on('pageerror', error => console.error(String(error)));
    await page.route(/./, route => {
      const {pathname} = new URL(route.request().url());
      if (pathname === '/') {
        return route.fulfill({contentType: 'text/html', body: '<script src="app_files.js"></script><script src="world_still.js"></script>'});
      }
      const file = pathname === '/world_still.js' ? script : path.join(site, pathname);
      if (!fs.existsSync(file)) return route.fulfill({status: 404, body: ''});
      return route.fulfill({contentType: types[path.extname(file)] || 'application/octet-stream', body: fs.readFileSync(file)});
    });
    await page.goto('https://pictures.test/');
    await page.waitForFunction(() => window.worldStill);
    // A PNG of the same picture is six times as large.
    const jpeg = await page.evaluate(async () => {
      const picture = new Image();
      picture.src = `data:image/png;base64,${await window.worldStill(1280, 720)}`;
      await picture.decode();
      const canvas = Object.assign(document.createElement('canvas'), {width: picture.width, height: picture.height});
      canvas.getContext('2d').drawImage(picture, 0, 0);
      return canvas.toDataURL('image/jpeg', .8).split(',')[1];
    });
    fs.writeFileSync(path.join(pack, 'world_still.jpg'), Buffer.from(jpeg, 'base64'));
  } finally {
    await browser.close();
    fs.rmSync(work, {recursive: true});
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
