import '../config/gloss_json_schema.dart';
import '../kinds/flow_map/panel_document.dart' show panelRoot;
import '../logic/json_schema.dart';
import '../property/json_path.dart';
import '../state/editor_store.dart';
import 'panel_json_schema.dart';

/// What the text of the open document may say. For a flow map that is the
/// world panel linked to it.
GlossJsonObject? codeModel(EditorStore store) => store.isPanelDoc
    ? worldPanelJsonSchema
    : glossJsonSchemaFor(store.docType.kind.name);

/// Where the setting [path] of the document stands in its text.
JsonPath codePath(EditorStore store, JsonPath path) =>
    store.isPanelDoc ? path.from(panelRoot) ?? JsonPath.document : path;
