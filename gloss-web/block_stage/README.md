# block_stage

Draws a piece of a Minecraft world in a browser canvas the way the 26.x client draws it: sky and
time of day, ground with corner shading and light, figures, items, texts, particles, beams, outlines.
It knows nothing about holograms, NPCs or documents. An editor keeps its own models, rigs, scenes and
screens and hands over meshes, texts, particles and a sky.

- `package:block_stage/block_stage.dart` is plain Dart. Everything that is calculated is in here and
  runs in a test on the VM, including the list of what a picture shows.
- `package:block_stage/web.dart` puts that list on a canvas with WebGL 2.

## Rules of the interface

Blocks and degrees. +X east, +Y up, +Z south. Yaw 0 looks south and grows to the west, pitch grows
downwards, as in the game. Colours are `0xAARRGGBB`. Time is in ticks, 20 to a second, with fractions.
Quads list their corners clockwise as seen from outside.

Everything that moves is a function of time and seed. The package never counts frames, so a clock can
stop, run slowly, go back and repeat.

## Stage

A `Stage` holds things by key. Adding, replacing or removing one thing leaves the others and their
buffers alone. Meshes and texts are kept by identity: hand over the same `Mesh` again and nothing is
uploaded.

```dart
final Stage stage = Stage(
  font: GameFont.fromJson(fontJson),
  particles: ParticleSheet.fromJson(particlesJson),
)
  ..sky = const StageSky(dayTime: 13000)
  ..ground = Ground(blocks: volume, box: const BlockBox(-48, -4, -48, 48, 12, 48));
stage.put(thing);            // adds it, or replaces the one with the same key
stage.remove('key');
stage.clear('hologram/');    // everything whose key starts so
```

| Thing | What it is |
| --- | --- |
| `Figure` | `FigurePart`s, each a mesh, a texture name and a matrix. Mobs, players, items, blocks, display entities. Has `billboard`, `flames`, `opacity`, `hurt`, `glow` (colour of the outline), `press` (a box to hit instead of the meshes) and `shadow`. A part has `tint`, `glint`, `bright` and `surface`. |
| `WorldText` | Rows of `TextRun`s in the game font. `billboard`, `plate`, `shadow`, `opacity`, `seeThrough`, `transform`. `WorldText.nameTag` is the name over a figure. |
| `ParticleSource` | A particle type, its `ParticleLook` and a function from tick to births. `ParticleBirth.to` gives one `trail` a target of its own. |
| `LightBeam` | The beam of a beacon, any height and colour. |
| `StageLines` | Lines of a width in pixels: `StageLines.box`, `StageLines.path`. |

Each thing may have a `range` in blocks after which it is not drawn, and a `StageLight` of its own.
Without one it takes the light of the ground where it stands.

- `Figure.shadow` is the radius of the round shadow. It has no default other than 0, so give each body
  its own (player 0.5, item 0.15 with `shadowStrength: 0.75`).
- A `WorldText` is invisible from behind, as in the client. `place` is the middle of its lower edge, for
  a name tag the middle of the upper one.
- Texts that lie on each other get the same `anchor` and an `order`: the box first, then the letters.
- What mixes is drawn from far to near by its distance, and only its front sides.

### Ground

`Ground` asks a `BlockVolume` for the `StageBlock` at a place. It makes meshes of 16 blocks a side with
the corner shading and the light of the client. `ground.changed(x, y, z)` renews only what the block
touches, `ground.lightAt(place)` tells the light.

```dart
StageBlock.solid(quads);                 // a full cube
StageBlock.solid(quads, glows: 15);      // a lamp
StageBlock(quads: quads);                // grass, a torch: hides, shades and stops nothing
StageBlock(quads: quads, boxes: ...);    // a slab: boxes are what a walker bumps into
StageBlock(quads: quads, joins: 'glass', boxes: ...);
```

`full`, `shades` and `dims: 15` are for full cubes only. A slab or a path with them turns the sides
beside it black. `GroundPlain(tile:, tint:, y:)` continues the surface until it is lost in the fog.
`GroundSheet`s name the textures; the one with `seeThrough: true` is for water and stained glass.

### Sky

`StageSky(dayTime:, day:, clouds:, viewDistance:, brightness:)`. `darkened` (0 to 1) and `nearFog` are the
two flags of a boss bar. `copyWith` changes one of them. A stage without a sky is transparent.

## Eye

An `Eye` is a place, a direction and a field of view; `Eye.flat` has a height in blocks instead. Two rigs
make one:

- `OrbitRig` turns around a target: `turnBy`, `slideBy`, `zoomBy`, `flyTo`, `carry` (goes along with
  something that walks). `frame(bounds, room)` and `framePoints(points, room)` put a subject whole into the
  middle of what a `FreeRoom` leaves free of the canvas. `flat: true` takes the perspective away, `floor` is
  the height the eye never goes below.
- `WalkRig` walks in first person: `input = WalkInput(...)`, `turnBy`, `walkTo(point, stop: 2.5)`. It stops
  at the boxes its `solids` function returns, steps over 0.6 blocks and jumps over one.

Both glide with the same spring and arrive at once with `calm: true`.

## Picture

`StageFrame.of(stage, eye: eye, time: ticks, width: w, height: h)` works out what is seen. The painter
draws exactly this list and tests can read it:

```dart
final StageFrame frame = StageFrame.of(stage, eye: eye, time: 40, width: 800, height: 600);
final Drawn line = frame.find('hologram/0')!;
line.kind;      // DrawnKind.text
line.place;     // Vector3, where it is in the world
line.size;      // Vector3, in blocks
line.colour;    // 0xAARRGGBB
line.text;      // 'Welcome'
line.light;     // StageLight(15, 0): sky, block
line.corners;   // where it is on the canvas, for a press area or a focus frame
frame.unseen;   // {'npc': Unseen.tooFar}: tooFar, outOfView, turnedAway, empty
```

`frame.pick(x, y)` follows the ray of a canvas position and returns a `StageHit`: key (empty for the
ground), part, distance, point, for texts the row and the letter, for the ground the block.
`letterHeightAt(frame, distance)` tells how many pixels a letter covers, to say how far a text can be read.

## Canvas

```dart
final StagePainter? painter = StagePainter.on(canvas);     // null without WebGL 2
await putEffects(painter.textures, (String file) => loadPixels('$assets/effects/$file'));
painter.textures
  ..put('blocks', TileImage(width, height, rgba))          // a sheet of 16 pixel tiles
  ..put('skin', TileImage.skin(width, height, rgba));

final StageLoop loop = StageLoop(
  painter: painter,
  stage: stage,
  rig: rig,
  clock: StageClock(),
  before: (double ticks) => movesByItself,                 // poses figures, true asks for more
  after: (StageFrame frame) => layPressAreas(frame),
);
loop.resize(width, height);                                // on every change of the size
loop.touch();                                              // something changed: one picture
loop.seen = false;                                         // scrolled away or in a hidden tab
```

The loop draws while the rig glides, or while the clock runs and something on the stage moves with it.
Otherwise it asks for no frame. When frames take too long it gives up pixels before samples and takes the
pixels back at rest. After a lost context it paints again by itself.

Its first picture has no clouds, sun, moon or stars, and a new texture gets its smaller versions one picture
later, so that something is there soon. `painter.paint(frame)` without `quick` is always whole.

`putEffects` loads the sheets the package needs itself: font, particles, sky, clouds, shadow, glint, water,
lava, fire. `TileStrip` is a texture with frames.

`painter.icon(figure, canvas, light: ItemLight.solid)` draws one figure without a world into a small square
canvas, for slots and lists. The figure lies between -0.5 and 0.5 with its front towards +Z.

## Pictures as files

```dart
final StagePicture shown = await loop.picture();           // what the canvas shows
final StagePicture other = await painter.picture(          // any stage, the canvas is left alone
  stage,
  eye: rig.eye,
  time: 40,
  width: 1920,
  height: 1080,
);
other.png;       // Uint8List, a PNG file
other.missing;   // textures that did not come in time, by name
```

Both wait until every texture the stage asks for is there, ten seconds unless `patience` says otherwise. The
largest size is 1920 x 1080: `painter.picture` throws a `RangeError` beyond it, `loop.picture` makes a larger
canvas smaller. `loop.picture` also works in a hidden tab, where the browser paints nothing, and then shows
the stage as it is now. Without a sky the background is see-through. With no canvas on the page, a painter on
a new `HTMLCanvasElement` does. `painter.pictureOf(() => frame)` takes a frame you make yourself and asks for
it again after each texture that comes, for figures that are only put on the stage with their texture.

## Test

`dart test` needs no browser. The browser checks of the editors look at the finished pictures.
