import 'dart:async';

import 'package:gloss_editor/host/app_files.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:jaspr/dom.dart' as dom;
import 'package:jaspr/jaspr.dart';

/// Draws a [Sprite] as a background, so that a part of a file needs no
/// canvas.
class SpriteView extends StatefulComponent {
  const SpriteView(this.sprite, this.files, {super.key});

  final Sprite sprite;
  final AppFiles files;

  @override
  State<SpriteView> createState() => _SpriteViewState();
}

class _SpriteViewState extends State<SpriteView> {
  String? _address;

  @override
  void initState() {
    super.initState();
    _find();
  }

  @override
  void didUpdateComponent(SpriteView oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.sprite.path != component.sprite.path) _find();
  }

  /// A page that runs from disk has its pictures as text, which takes a
  /// moment.
  void _find() {
    final String path = component.sprite.path;
    if (path.startsWith(RegExp('data:|blob:'))) {
      _address = path;
      return;
    }
    _address = null;
    unawaited(
      component.files.picture(path).then((String address) {
        if (mounted && component.sprite.path == path) {
          setState(() => _address = address);
        }
      }, onError: (Object _) {}),
    );
  }

  @override
  Component build(BuildContext context) {
    final Sprite sprite = component.sprite;
    final ({double height, double width, double x, double y})? part =
        sprite.part;
    final double size = sprite.size;
    final double scale = part == null ? 1 : size / part.width;
    final String? address = _address;
    return dom.span(
      styles: dom.Styles(
        raw: <String, String>{
          'display': 'block',
          'width': '${size}px',
          'height': '${size}px',
          'overflow': 'hidden',
          'position': 'relative',
        },
      ),
      attributes: <String, String>{
        if (sprite.label.isEmpty) 'aria-hidden': 'true',
        if (sprite.label.isNotEmpty) ...<String, String>{
          'role': 'img',
          'aria-label': sprite.label,
        },
      },
      <Component>[
        if (address != null)
          dom.img(
            src: address,
            alt: '',
            attributes: const <String, String>{'draggable': 'false'},
            styles: dom.Styles(
              raw: <String, String>{
                'image-rendering': 'pixelated',
                'position': 'absolute',
                'max-width': 'none',
                if (part == null) ...<String, String>{
                  'inset': '0',
                  'width': '100%',
                  'height': '100%',
                  'object-fit': 'contain',
                } else ...<String, String>{
                  'transform-origin': '0 0',
                  'transform':
                      'scale($scale) translate(${-part.x}px, ${-part.y}px)',
                },
              },
            ),
          ),
      ],
    );
  }
}
