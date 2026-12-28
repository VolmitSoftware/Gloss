import 'package:arcane_ui/arcane_ui.dart' show SlotRegistry, Widget;
import 'package:arcane_ui_jaspr/arcane_ui_jaspr.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:jaspr/jaspr.dart' show Component;

import 'browser_host.dart';
import 'draw/drawn_picture.dart';
import 'draw/sprite.dart';
import 'world/world_stage.dart';

/// The other halves of the slots in `app/lib/stage/slots.dart`.
SlotRegistry<Component> editorSlots(BrowserHost host) => webSlots()
  ..register(pictureSlot, DrawnPictureView.new)
  ..register(spriteSlot, (Sprite sprite) => SpriteView(sprite, host.files))
  ..registerLayout(
    worldSlot,
    (WorldPicture picture, Component Function(Widget) render) =>
        WorldStage(picture, host.world, host.pictures, render),
  );
