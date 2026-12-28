// What a stage paints. It has no elements to ask, so two pictures of it are
// compared: `picture(page)` is taken before and after something is done, and
// `apart` says how much of it is another colour, from 0 to 1.
const {fault} = require('./look.cjs');

async function picture(page) {
  const png = await page.locator('#stage canvas').first().screenshot({animations: 'disabled'});
  return page.evaluate(async text => {
    const bytes = Uint8Array.from(atob(text), one => one.charCodeAt(0));
    const image = await createImageBitmap(new Blob([bytes], {type: 'image/png'}));
    const pen = new OffscreenCanvas(image.width, image.height).getContext('2d', {willReadFrequently: true});
    pen.drawImage(image, 0, 0);
    return [...pen.getImageData(0, 0, image.width, image.height).data];
  }, png.toString('base64'));
}

// Moves the pointer onto a painted thing. The stage finds it by the place; its
// element is only there for the keys and for a screen reader.
async function point(page, thing) {
  const box = await thing.boundingBox();
  await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
}

async function press(page, thing) {
  await point(page, thing);
  await page.mouse.down();
  await page.mouse.up();
}

function apart(before, after) {
  if (before.length !== after.length) return 1;
  let other = 0;
  for (let at = 0; at < before.length; at += 4) {
    if ([0, 1, 2].some(part => Math.abs(before[at + part] - after[at + part]) > 24)) other++;
  }
  return other / (before.length / 4);
}

// Waits until the stage is `least` apart from the picture `before`.
async function repaints(page, where, before, least = 0.0005) {
  let last = 0;
  for (let time = 0; time < 30; time++) {
    last = apart(before, await picture(page));
    if (last >= least) return;
    await page.waitForTimeout(150);
  }
  fault(where, `the stage stays as it is (${last.toFixed(5)})`);
}

// Waits until the stage looks as in `before` again.
async function returns(page, where, before, most = 0.002) {
  let last = 0;
  for (let time = 0; time < 30; time++) {
    last = apart(before, await picture(page));
    if (last <= most) return;
    await page.waitForTimeout(150);
  }
  fault(where, `the stage does not come back (${last.toFixed(5)} apart)`);
}

module.exports = {apart, picture, point, press, repaints, returns};
