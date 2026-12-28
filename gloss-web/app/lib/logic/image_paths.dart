/// Image paths a menu references, and byte sizes for quota and export
/// summaries. Pure: the export, settings and image manager dialogs share them.
library;

/// Human-readable byte size for quota meters and export summaries.
String huiFormatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final double kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(kb < 10 ? 1 : 0)} KB';
  final double mb = kb / 1024;
  return '${mb.toStringAsFixed(mb < 10 ? 2 : 1)} MB';
}
