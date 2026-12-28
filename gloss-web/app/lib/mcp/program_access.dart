import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:mcp_link/panel.dart';

import '../config/links.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import 'gloss_mcp.dart';
import 'surface.dart';

/// The mark in the footer, and the panel behind it.
class ProgramAccess extends StatelessWidget {
  const ProgramAccess({super.key});

  @override
  Widget build(BuildContext context) {
    final GlossMcp mcp = EditorScope.of(context).mcp;
    return McpMark(
      link: mcp.link,
      guide: huiMcpDocsUrl,
      onDownload: () => unawaited(mcp.download()),
      onCopy: mcp.copy,
      words: _words(),
    );
  }

  static McpWords _words() {
    final Map<String, Object?> file = <String, Object?>{
      'file': glossSurface.file,
    };
    return McpWords(
      title: huiText('Agent access (MCP)'),
      access: huiText('Access'),
      off: huiText('Off'),
      read: huiText('Read only'),
      edit: huiText('Edit draft'),
      reach: huiText(
        'While access is on, every program of your user account can use it.',
      ),
      status: huiText('Status'),
      tryNow: huiText('Try now'),
      connected: huiText('Connected'),
      waiting: huiText('Waiting for {file}', file),
      resting: huiText('Not connected'),
      asks: huiText('The browser asks for permission'),
      refused: huiText('Blocked by the browser'),
      refusedHelp: huiText(
        'Allow access to apps on this device in the site settings of the browser.',
      ),
      stranger: huiText('Wrong key'),
      strangerHelp: huiText(
        'Download {file} again and restart your MCP client.',
        file,
      ),
      outdated: huiText('Other version'),
      taken: huiText('Another page has the access'),
      unsupported: huiText('Not possible in this browser'),
      unsupportedHelp: huiText(
        'Safari does not let this page reach programs on this computer. Use Chrome, Edge or Firefox.',
      ),
      program: huiText('Program'),
      download: huiText('Download {file}', file),
      needs: huiText('Needs Node.js 20 or newer.'),
      newKey: huiText('New key'),
      newKeyTip: huiText('New key. Files from before stop working.'),
      command: huiText('Command'),
      powerShell: huiText('Command (PowerShell)'),
      copy: huiText('Copy command'),
      close: huiText('Close'),
    );
  }
}
