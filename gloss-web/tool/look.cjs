// What holds for every screen, whatever is on it. A check opens the page,
// goes somewhere and calls `look(page, 'where it is')`; at the end `finish()`
// prints what is wrong and sets the exit code.
//   const {fault, finish, look, quiet, until} = require('../look.cjs');
const faults = [];
const fault = (where, text) => faults.push(`${where}: ${text}`);

const controls = 'button|link|textbox|searchbox|combobox|spinbutton|checkbox|switch|radio|slider|tab|menuitem|menuitemradio|menuitemcheckbox|option';
const unnamed = new RegExp(`^\\s*- (?:${controls})(?: \\[[^\\]]*\\])*(?::.*)?$`);

// Runs in the page.
function measure() {
  const shown = element => {
    const box = element.getBoundingClientRect();
    if (box.width === 0 || box.height === 0) return false;
    return element.checkVisibility({opacityProperty: true, visibilityProperty: true});
  };
  const name = element => element.getAttribute('aria-label') || element.textContent.trim().slice(0, 40)
    || element.id || element.tagName.toLowerCase();
  // What a scroller or a clipped picture cuts off is meant to be cut off.
  const cut = element => {
    for (let above = element.parentElement; above; above = above.parentElement) {
      if (getComputedStyle(above).overflowX !== 'visible') return true;
    }
    return false;
  };
  const found = [];
  const root = document.scrollingElement;
  if (root.scrollWidth > innerWidth) found.push(`the page is ${root.scrollWidth - innerWidth} px too wide`);
  for (const one of [root, document.body]) {
    if (one.scrollHeight > innerHeight) found.push(`the page scrolls by ${one.scrollHeight - innerHeight} px`);
  }

  // What lies over a painted stage is as large as the game draws it.
  const drawn = '#stage [role=group]:has(canvas) button, #stage [role=application] button';
  const finger = matchMedia('(pointer: coarse)').matches;
  for (const element of document.querySelectorAll('button, a[href], input, select, textarea, [role=button], [role=tab], [role=option]')) {
    if (!shown(element)) continue;
    const box = element.getBoundingClientRect();
    if ((box.left < -1 || box.right > innerWidth + 1) && !cut(element)) found.push(`"${name(element)}" leaves the window`);
    // The frame around a field takes the press as well.
    // The info mark behind a label has the height of its line.
    const least = finger ? 40 : element.matches('a[aria-label][target=_blank]') ? 18 : 22;
    if (box.height < least && !element.matches('input, textarea') && !element.matches(drawn)) {
      found.push(`"${name(element)}" is ${Math.round(box.height)} px high`);
    }
  }

  const framed = element => {
    const style = getComputedStyle(element), box = element.getBoundingClientRect();
    return box.width > 160 && box.height > 90
      && ['Top', 'Right', 'Bottom', 'Left'].every(side => parseFloat(style[`border${side}Width`]) > 0
        && !/^rgba\(.*, 0\)$|^transparent$/.test(style[`border${side}Color`]));
  };
  for (const element of document.querySelectorAll('div, section, aside, main, article')) {
    if (!shown(element) || !framed(element)) continue;
    for (let above = element.parentElement; above; above = above.parentElement) {
      if (above.tagName === 'DIALOG') break;
      if (framed(above)) {
        found.push(`the box "${name(element)}" stands in another box`);
        break;
      }
    }
  }

  const ids = new Map();
  for (const element of document.querySelectorAll('[id]')) ids.set(element.id, (ids.get(element.id) || 0) + 1);
  for (const [id, count] of ids) if (count > 1) found.push(`${count} elements have the id "${id}"`);
  return [...new Set(found)];
}

async function look(page, where) {
  for (const text of await page.evaluate(measure)) fault(where, text);
  for (const line of (await page.locator('body').ariaSnapshot()).split('\n')) {
    if (unnamed.test(line)) fault(where, `no name: ${line.trim()}`);
  }
}

// Runs in the page. The words of the interface and what lies behind them; what
// a stage draws and what the font of the game writes has the colors of the
// game.
function pale() {
  const pen = new OffscreenCanvas(1, 1).getContext('2d', {willReadFrequently: true});
  const known = new Map();
  const read = color => {
    if (!known.has(color)) {
      pen.clearRect(0, 0, 1, 1);
      pen.fillStyle = color;
      pen.fillRect(0, 0, 1, 1);
      const [r, g, b, a] = pen.getImageData(0, 0, 1, 1).data;
      known.set(color, [r, g, b, a / 255]);
    }
    return known.get(color);
  };
  const over = (top, below) => [0, 1, 2].map(at => top[at] * top[3] + below[at] * (1 - top[3])).concat(1);
  const light = color => [0.2126, 0.7152, 0.0722].reduce((sum, part, at) => {
    const one = color[at] / 255;
    return sum + part * (one <= 0.03928 ? one / 12.92 : ((one + 0.055) / 1.055) ** 2.4);
  }, 0);
  const found = new Set();
  const words = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (words.nextNode()) {
    const element = words.currentNode.parentElement;
    if (!words.currentNode.data.trim() || !element.checkVisibility({opacityProperty: true, visibilityProperty: true})) continue;
    if (element.closest('#stage, svg, style, script, :disabled, [aria-disabled=true]')) continue;
    if (getComputedStyle(element).fontFamily.includes('Minecraftia')) continue;
    const layers = [];
    for (let at = element; at; at = at.parentElement) {
      const layer = read(getComputedStyle(at).backgroundColor);
      if (layer[3] > 0) layers.push(layer);
      if (layer[3] === 1) break;
    }
    const behind = layers.reverse().reduce((below, layer) => over(layer, below), [255, 255, 255, 1]);
    const style = getComputedStyle(element);
    const [a, b] = [light(over(read(style.color), behind)), light(behind)].sort((one, two) => two - one);
    const size = parseFloat(style.fontSize), least = size >= 24 || size >= 18.6 && Number(style.fontWeight) >= 700 ? 3 : 4.5;
    const ratio = (a + 0.05) / (b + 0.05);
    if (ratio < least) found.add(`"${words.currentNode.data.trim().slice(0, 30)}" has a contrast of ${ratio.toFixed(2)}`);
  }
  return [...found];
}

async function contrast(page, where) {
  for (const text of await page.evaluate(pale)) fault(where, text);
}

// Waits until `holds` is true in the page and says what never happened.
async function until(page, where, holds, argument) {
  try {
    await page.waitForFunction(holds, argument, {timeout: 15000});
    return true;
  } catch (_) {
    fault(where, 'it never happened');
    return false;
  }
}

// `problems` are the messages of the console; `expected` names the ones that
// belong to the check.
function quiet(problems, where, expected = /GPU stall due to ReadPixels/) {
  for (const text of new Set(problems)) if (!expected.test(text)) fault(where, `console: ${text}`);
}

function finish(name) {
  const all = [...new Set(faults)];
  for (const text of all) console.log(text);
  console.log(all.length ? `${name}: ${all.length} faults` : `${name}: ok`);
  process.exitCode = all.length ? 1 : 0;
}

module.exports = {contrast, fault, finish, look, quiet, until};
