/// The chat of the plugin's own classes against the one of the stage.
library;

import 'package:gloss_editor/logic/channel_body.dart';
import 'package:gloss_editor/logic/channel_preview.dart';
import 'package:gloss_editor/logic/channel_throttle.dart';
import 'package:gloss_editor/logic/mc_text.dart';
import 'package:gloss_editor/model/gloss_channel.dart';
import 'package:test/test.dart';

import '../vectors/cases.dart';

void main() {
  vectors('chat-body', (VectorCase row) {
    final Object? held = row['item'];
    final ChannelBody body = ChannelBody.of(
      GlossChannelDoc.fromJson(row['document']),
      row['message']! as String,
      viewer: row['viewer']! as String,
      displayName: row['displayName'] as String?,
      item: held == null
          ? null
          : ChatItem(
              objectOf(held)['id']! as String,
              objectOf(held)['name']! as String,
              amount: whole(objectOf(held)['amount']),
            ),
      style: const McSpan(text: '', rgb: mcDefaultTextColor),
    );
    expect(_joined(body.spans), <String>[
      for (final VectorCase part in rowsOf(row['shown']))
        if ((part['text']! as String).isNotEmpty)
          '${part['text']} ${part['color'] ?? '#FFFFFF'} ${part['formats']}',
    ]);
    expect(body.mentioned, row['mentioned']);
  });

  vectors('chat-throttle', (VectorCase row) {
    final VectorCase settings = objectOf(row['throttle']);
    final ChannelThrottle throttle = ChannelThrottle();
    expect(<String>[
      for (final VectorCase sent in rowsOf(row['sent']))
        switch (throttle.check(
          sent['text']! as String,
          number(sent['timeMs']),
          GlossChannelThrottle(
            repeatWindowTicks: whole(settings['repeatWindowTicks']),
            maxRepeats: whole(settings['maxRepeats']),
            minIntervalTicks: whole(settings['minIntervalTicks']),
          ),
        )) {
          ChannelVerdict.ok => 'OK',
          ChannelVerdict.tooFast => 'TOO_FAST',
          ChannelVerdict.repeat => 'REPEAT',
        },
    ], row['verdicts']);
  });

  vectors('channel-looks', (VectorCase row) {
    final ChannelPreview preview = channelPreview(
      GlossChannelDoc.fromJson(row['document']),
      message: 'hello',
      sample: <String, Object>{'viewer.health': number(row['health'])},
    );
    expect(preview.look ?? '', row['look']);
  });

  test('a mention that leaves its colour open colours what follows', () {
    final GlossChannelDoc channel = GlossChannelDoc()
      ..mentions.render = '&6@{{ mention.name }}';
    final ChannelBody body = ChannelBody.of(
      channel,
      'to @Steve now',
      viewer: 'Steve',
      style: const McSpan(text: '', rgb: 0xAAAAAA),
    );
    expect(_joined(body.spans), <String>[
      'to  #AAAAAA ',
      '@Steve now #FFAA00 ',
    ]);
  });

  test('the recipient is the one who reads, in texts and in conditions', () {
    final GlossChannelDoc channel = GlossChannelDoc.fromJson(<String, Object?>{
      'schemaVersion': 2,
      'channel': <String, Object?>{'name': 'private'},
      'format': '{{ sender.name }} to {{ recipient.name }}',
      'variants': <Object?>[
        <String, Object?>{
          'id': 'staff',
          'priority': 1,
          'when': "hasPermission('recipient', 'chat.staff')",
          'format': '{{ recipient.health }}',
        },
      ],
    });
    ChannelPreview read(Set<String> permissions) => channelPreview(
      channel,
      message: 'hello',
      sample: const <String, Object>{'subject.health': 18.0},
      viewerPermissions: permissions,
    );
    expect(read(const <String>{}).text, 'Alex to Steve');
    expect(read(const <String>{'chat.staff'}).text, '18');
  });

  test('what answers the pointer keeps its place', () {
    final ChannelPreview preview = channelPreview(
      GlossChannelDoc(
        format:
            "<hover:show_text:'{{ card }}'>{{ sender.name }}</hover>: "
            '{{ message }}',
        card: <String>['&6{{ sender.name }}', 'World'],
      ),
      message: 'see [item] at https://example.net/shop',
    );
    expect(
      preview.render.plainText,
      'Alex: see [Diamond Sword] at example.net',
    );
    final Map<String, ChatTouch> touched = <String, ChatTouch>{
      for (final ChatSpan part in preview.spans)
        if (part.touch case final ChatTouch touch) part.span.text: touch,
    };
    expect(touched.keys, <String>['Alex', '[Diamond Sword]', 'example.net']);
    expect(touched['Alex']!.tip!.plainText, 'Alex\nWorld');
    expect(touched['[Diamond Sword]']!.item!.id, 'minecraft:diamond_sword');
    expect(touched['example.net']!.url, 'https://example.net/shop');
  });
}

/// Neighbours that look the same count as one, as in the vectors.
List<String> _joined(List<ChatSpan> spans) {
  final List<McSpan> joined = <McSpan>[];
  for (final ChatSpan part in spans) {
    if (part.span.text.isEmpty) continue;
    if (joined.isNotEmpty &&
        joined.last.withText('') == part.span.withText('')) {
      joined.last = joined.last.withText(
        '${joined.last.text}${part.span.text}',
      );
    } else {
      joined.add(part.span);
    }
  }
  return <String>[
    for (final McSpan span in joined)
      '${span.text} #${span.color.toRadixString(16).padLeft(6, '0').toUpperCase()} '
          '${span.bold ? 'B' : ''}${span.italic ? 'I' : ''}'
          '${span.underlined ? 'U' : ''}${span.strikethrough ? 'S' : ''}'
          '${span.obfuscated ? 'O' : ''}',
  ];
}
