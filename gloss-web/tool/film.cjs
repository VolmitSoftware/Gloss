// Films the scenes of the documentation: silent WebM clips of 1920 x 1080
// with the names that the pages of the documentation use.
//   node tool/film.cjs                every scene
//   node tool/film.cjs motd names     only these
//   REHEARSE=1 node tool/film.cjs     goes through them without a film
// The clips go to clips/ in the build. FFMPEG names another ffmpeg. A scene
// fails when its document does not say in the end what the scene is about.
const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');
const {open} = require('./page.cjs');
const {fault, finish, quiet} = require('./look.cjs');
const {field} = require('./hand.cjs');

const rehearse = process.env.REHEARSE !== undefined;
const clips = path.join(process.env.BUILD_DIR || path.resolve(__dirname, '../build'), 'clips');
const size = {width: 1920, height: 1080};
const largest = 25 * 1024 * 1024;

const run = args => {
  const {status, stderr, error} = spawnSync(process.env.FFMPEG || 'ffmpeg', ['-v', 'error', ...args], {encoding: 'utf8'});
  if (status !== 0) throw new Error(`ffmpeg: ${error || stderr}`);
};

// Runs in the page. It is a popover, so that it stays above a dialog.
function drawPointer() {
  const pointer = document.createElement('div');
  pointer.popover = 'manual';
  pointer.ariaHidden = 'true';
  pointer.style.cssText = 'position:fixed;inset:auto;margin:0;padding:0;border:0;background:none;overflow:visible;pointer-events:none;width:22px;height:30px';
  pointer.innerHTML = '<svg width="22" height="30" viewBox="0 0 22 30"><path d="M2 2v22l6-6 5 11 4-2-5-11h9z" fill="#fff" stroke="#000" stroke-width="1.3"/></svg>';
  document.body.append(pointer);
  addEventListener('mousemove', event => {
    if (pointer.matches(':popover-open')) pointer.hidePopover();
    pointer.showPopover();
    pointer.style.left = `${event.clientX}px`;
    pointer.style.top = `${event.clientY}px`;
  }, true);
}

// A hand that people can follow: it travels to what it presses and types
// letter by letter.
function handOf(page) {
  let from = {x: size.width / 2, y: size.height / 2};
  const rest = (ms = 900) => page.waitForTimeout(rehearse ? Math.min(ms, 120) : ms);
  const find = target => typeof target === 'string' ? page.getByRole('button', {name: target, exact: true}).first() : target;

  async function placeOf(target) {
    if (target.x !== undefined) return target;
    const one = find(target);
    await one.evaluate(element => element.scrollIntoView({block: 'nearest'}));
    await rest(200);
    const {x, y, width, height} = await one.boundingBox();
    return {x: x + Math.min(width / 2, 160), y: y + height / 2};
  }

  // `target` is the name of a button, a locator or a point.
  async function to(target) {
    const next = await placeOf(target);
    const steps = rehearse ? 2 : 26;
    for (let step = 1; step <= steps; step++) {
      const part = step / steps, eased = part * part * (3 - 2 * part);
      await page.mouse.move(from.x + (next.x - from.x) * eased, from.y + (next.y - from.y) * eased);
      await rest(14);
    }
    from = next;
    await rest(250);
    return next;
  }

  async function press(target, options = {}) {
    const {x, y} = await to(target);
    await page.mouse.click(x, y, options);
    await rest(700);
  }

  async function key(name) {
    await page.keyboard.press(name);
    await rest(1100);
  }

  // `label` is the name of a field, or the field.
  async function write(label, value) {
    const one = typeof label === 'string' ? field(page, label) : label;
    await press(one);
    await page.keyboard.press('ControlOrMeta+a');
    await page.keyboard.type(value, {delay: rehearse ? 0 : 60});
    await page.keyboard.press('Tab');
    // The next control would show its tip.
    await page.evaluate(() => document.activeElement?.blur());
    await rest(1100);
  }

  async function choose(label, option) {
    await press(field(page, label));
    await press(page.getByRole('option', {name: option}).first());
  }

  const tab = name => press(page.getByRole('tab', {name: new RegExp(`^${name}`)}).first());
  // Shows the settings below a heading.
  async function heading(name) {
    const one = page.locator('button[aria-expanded]').filter({hasText: name}).first();
    if (await one.getAttribute('aria-expanded') === 'false') await press(one);
    else await to(one);
    await rest(700);
  }
  return {choose, heading, key, page, press, rest, tab, write};
}

async function record(page, name) {
  const frames = [], folder = path.join(clips, `${name}-frames`);
  fs.rmSync(folder, {recursive: true, force: true});
  fs.mkdirSync(folder, {recursive: true});
  const session = await page.context().newCDPSession(page);
  let films = true;
  session.on('Page.screencastFrame', async ({data, metadata, sessionId}) => {
    if (!films) return;
    const file = path.join(folder, `${String(frames.length).padStart(6, '0')}.jpg`);
    fs.writeFileSync(file, Buffer.from(data, 'base64'));
    frames.push({file, at: metadata.timestamp});
    await session.send('Page.screencastFrameAck', {sessionId}).catch(() => {});
  });
  await session.send('Page.startScreencast', {format: 'jpeg', quality: 92, maxWidth: size.width, maxHeight: size.height, everyNthFrame: 1});
  const begun = Date.now() / 1000;
  return async () => {
    films = false;
    await session.send('Page.stopScreencast');
    const end = Date.now() / 1000;
    if (frames.length < 40) throw new Error(`only ${frames.length} pictures were taken`);
    // A page that rests sends no pictures, so each one stays until the next.
    const list = frames.map(({file, at}, index) => {
      const next = index + 1 < frames.length ? frames[index + 1].at : Math.max(end, at + 1 / 30);
      return `file '${file}'\nduration ${Math.max(0.001, next - (index === 0 ? Math.min(begun, at) : at)).toFixed(4)}`;
    });
    fs.writeFileSync(path.join(folder, 'list.txt'), `${list.join('\n')}\nfile '${frames.at(-1).file}'\n`);
    const clip = path.join(clips, `${name}-editor.webm`);
    run(['-y', '-f', 'concat', '-safe', '0', '-i', path.join(folder, 'list.txt'), '-an', '-r', '30',
      '-c:v', 'libvpx-vp9', '-cpu-used', '6', '-row-mt', '1', '-crf', '31', '-b:v', '0', '-pix_fmt', 'yuv420p', clip]);
    run(['-i', clip, '-f', 'null', '-']);
    fs.rmSync(folder, {recursive: true});
    const bytes = fs.statSync(clip).size;
    if (bytes > largest) fault(name, `the clip has ${Math.round(bytes / 1e6)} MB`);
    console.log(`${clip}  ${Math.round(end - begun)} s, ${(bytes / 1e6).toFixed(1)} MB`);
  };
}

async function film(name, {before, act, after, ...options}) {
  const {browser, page, problems} = await open({hosted: true, ...size, ...options});
  page.setDefaultTimeout(8000);
  try {
    await page.locator('main').waitFor();
    await page.evaluate(drawPointer);
    const hand = handOf(page);
    await before?.(hand);
    await hand.rest(1200);
    const stop = rehearse ? null : await record(page, name);
    await hand.rest(1500);
    await act(hand);
    await hand.rest(2200);
    await stop?.();
    await after?.(page, name);
  } catch (error) {
    fault(name, String(error).split('\n').slice(0, 4).join(' '));
    await page.screenshot({path: path.join(clips, `${name}-failed.png`)}).catch(() => {});
  } finally {
    quiet(problems, name);
    await browser.close();
  }
}

(async () => {
  fs.mkdirSync(clips, {recursive: true});
  const scenes = require('./scenes.cjs'), wanted = process.argv.slice(2);
  for (const name of wanted) if (!scenes[name]) throw new Error(`No scene "${name}". There are: ${Object.keys(scenes).join(' ')}`);
  for (const name of wanted.length ? wanted : Object.keys(scenes)) await film(name, scenes[name]);
  finish('film');
})();
