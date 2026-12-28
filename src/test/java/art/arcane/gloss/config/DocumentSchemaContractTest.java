package art.arcane.gloss.config;

import art.arcane.gloss.animation.AnimationDoc;
import art.arcane.gloss.animation.AnimationMode;
import art.arcane.gloss.doc.DocumentEnvelope;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.emoji.EmojiDoc;
import art.arcane.gloss.panel.PanelDefinition;
import art.arcane.gloss.panel.PanelFollow;
import art.arcane.gloss.panel.PanelFollowMode;
import art.arcane.gloss.panel.PanelFollowRotation;
import art.arcane.gloss.panel.PanelIds;
import art.arcane.gloss.panel.PanelTransform;
import art.arcane.gloss.panel.PanelVisibility;
import art.arcane.gloss.panel.PanelVisibilityMode;
import com.google.gson.Gson;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.TreeSet;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** The schemas of menus, animations, emoji and panels name what the code that reads them takes. */
class DocumentSchemaContractTest {
    private static final Gson GSON = new Gson();
    private static final String PANEL = "6f1c1c2e-7d0c-4c55-9d5a-0a7c1a2b3c4d";
    private static final String WORLD = "00000000-0000-0001-0000-000000000002";

    @Test
    void animationsNameEveryFieldModeAndLimit() throws IOException {
        JsonObject schema = read("gloss-animations");
        JsonObject properties = schema.getAsJsonObject("properties");
        JsonObject interval = properties.getAsJsonObject("frameIntervalMs");

        assertEquals(document(AnimationDoc.class), names(properties));
        assertEnvelope(properties, AnimationDoc.CURRENT_SCHEMA_VERSION);
        assertEquals(serialized(AnimationMode.values()), strings(properties.getAsJsonObject("mode").getAsJsonArray("enum")));
        assertEquals(AnimationDoc.MIN_FRAME_INTERVAL_MS, interval.get("minimum").getAsLong());
        assertEquals(AnimationDoc.MAX_FRAME_INTERVAL_MS, interval.get("maximum").getAsLong());
        JsonObject bare = animation();
        bare.remove("frameIntervalMs");
        assertEquals(GSON.fromJson(bare, AnimationDoc.class).frameIntervalMs(), interval.get("default").getAsLong());
        assertRequired(schema, animation(), AnimationDoc.class);
    }

    @Test
    void emojiNameEveryField() throws IOException {
        JsonObject schema = read("gloss-emoji");
        JsonObject properties = schema.getAsJsonObject("properties");
        JsonObject bare = emoji();
        bare.remove("trigger");
        bare.remove("enabled");
        EmojiDoc defaults = GSON.fromJson(bare, EmojiDoc.class);

        assertEquals(document(EmojiDoc.class), names(properties));
        assertEnvelope(properties, EmojiDoc.CURRENT_SCHEMA_VERSION);
        assertEquals(defaults.trigger(), properties.getAsJsonObject("trigger").get("default").getAsString());
        assertEquals(defaults.enabled(), properties.getAsJsonObject("enabled").get("default").getAsBoolean());
        assertRequired(schema, emoji(), EmojiDoc.class);
    }

    @Test
    void panelsNameEveryFieldChoiceAndLimit() throws IOException {
        JsonObject schema = read("gloss-panels");
        JsonObject properties = schema.getAsJsonObject("properties");
        JsonObject definitions = schema.getAsJsonObject("$defs");
        JsonObject transform = properties(definitions, "transform");
        JsonObject follow = properties(definitions, "follow");
        JsonObject visibility = properties(definitions, "visibility");

        assertEquals(document(PanelDefinition.class), names(properties));
        assertEquals(components(PanelTransform.class), names(transform));
        assertEquals(components(PanelFollow.class), names(follow));
        assertEquals(components(PanelVisibility.class), names(visibility));
        assertEnvelope(properties, PanelDefinition.CURRENT_SCHEMA_VERSION);
        assertEquals(PanelIds.MAX_ID_LENGTH, properties.getAsJsonObject("id").get("maxLength").getAsInt());
        assertEquals(PanelIds.MAX_MENU_ID_LENGTH, properties.getAsJsonObject("rootMenuId").get("maxLength").getAsInt());
        assertEquals(PanelTransform.MIN_SCALE, transform.getAsJsonObject("scale").get("minimum").getAsDouble());
        assertEquals(PanelTransform.MAX_SCALE, transform.getAsJsonObject("scale").get("maximum").getAsDouble());
        assertEquals(serialized(PanelFollowMode.values()), strings(follow.getAsJsonObject("mode").getAsJsonArray("enum")));
        assertEquals(serialized(PanelFollowRotation.values()), strings(follow.getAsJsonObject("rotation").getAsJsonArray("enum")));
        assertEquals(serialized(PanelVisibilityMode.values()), strings(visibility.getAsJsonObject("mode").getAsJsonArray("enum")));
        assertEquals(PanelVisibility.MAX_VIEW_RANGE, visibility.getAsJsonObject("viewRange").get("maximum").getAsDouble());
        assertEquals(PanelVisibility.MAX_INTERACTION_RANGE,
            visibility.getAsJsonObject("interactionRange").get("maximum").getAsDouble());
        assertRequired(schema, panel(), PanelDefinition.class);
        assertRequired(definitions.getAsJsonObject("transform"), panel().getAsJsonObject("transform"), PanelTransform.class);
        assertRequired(definitions.getAsJsonObject("follow"), panel().getAsJsonObject("follow"), PanelFollow.class);
        assertRequired(definitions.getAsJsonObject("visibility"), panel().getAsJsonObject("visibility"), PanelVisibility.class);
    }

    @Test
    void menusNameEveryFieldAndTheirLooks() throws IOException {
        JsonObject schema = read("gloss");
        JsonObject properties = schema.getAsJsonObject("properties");
        JsonObject variants = properties.getAsJsonObject("variants");
        JsonObject variant = schema.getAsJsonObject("$defs").getAsJsonObject("menuVariant");
        Set<String> fields = Arrays.stream(MenuDefinitionData.class.getDeclaredFields())
            .filter(field -> !Modifier.isStatic(field.getModifiers())).map(Field::getName)
            .collect(Collectors.toCollection(TreeSet::new));
        fields.remove("id");
        fields.add("actions");

        assertEquals(fields, names(properties));
        assertEquals("#/$defs/menuVariant", variants.getAsJsonObject("items").get("$ref").getAsString());
        assertEquals(components(MenuDefinitionData.Variant.class), names(variant.getAsJsonObject("properties")));
        assertRequired(variant, look("a"), MenuDefinitionData.Variant.class);
        int most = variants.get("maxItems").getAsInt();
        assertEquals(most, menu(most).getVariants().size());
        assertThrows(IllegalArgumentException.class, () -> menu(most + 1).getVariants());
    }

    /** Leaves out one field after the other: the document falls only for those the schema requires. */
    private static void assertRequired(JsonObject schema, JsonObject complete, Class<?> type) {
        assertDoesNotThrow(() -> parse(complete, type));
        Set<String> required = new TreeSet<>();
        for (String name : complete.keySet()) {
            JsonObject without = complete.deepCopy();
            without.remove(name);
            try {
                parse(without, type);
            } catch (RuntimeException rejected) {
                required.add(name);
            }
        }
        assertEquals(required, new TreeSet<>(strings(schema.getAsJsonArray("required"))));
    }

    private static Object parse(JsonObject document, Class<?> type) {
        return DocumentParsers.parseJson(type.getSimpleName(), document.toString(), type);
    }

    private static void assertEnvelope(JsonObject properties, int version) {
        JsonObject revision = properties.getAsJsonObject("revision");
        assertEquals(version, properties.getAsJsonObject("schemaVersion").get("const").getAsInt());
        assertEquals(DocumentEnvelope.INITIAL_REVISION, revision.get("minimum").getAsLong());
        assertEquals(DocumentEnvelope.MAX_SAFE_REVISION, revision.get("maximum").getAsLong());
    }

    private static JsonObject animation() {
        return object("{\"schemaVersion\":1,\"revision\":1,\"show\":true,\"mode\":\"ascend\",\"frameIntervalMs\":500,\"frames\":[\"a\"]}");
    }

    private static JsonObject emoji() {
        return object("{\"schemaVersion\":1,\"revision\":1,\"show\":true,\"trigger\":\"<3\",\"emoji\":\"U+2764;\",\"enabled\":true}");
    }

    private static JsonObject panel() {
        return object("{\"schemaVersion\":1,\"id\":\"spawn/board\",\"uuid\":\"" + PANEL + "\",\"revision\":1,"
            + "\"rootMenuId\":\"hub\",\"show\":true,"
            + "\"transform\":{\"worldKey\":\"minecraft:overworld\",\"worldUuid\":\"" + WORLD + "\",\"x\":1,\"y\":2,\"z\":3,"
            + "\"yaw\":0,\"pitch\":0,\"roll\":0,\"scale\":1},"
            + "\"follow\":{\"mode\":\"none\",\"targetPlayerUuid\":null,\"rotation\":\"fixed\"},"
            + "\"visibility\":{\"mode\":\"public\",\"viewPermission\":null,\"interactPermission\":null,\"viewRange\":64,\"interactionRange\":8}}");
    }

    private static JsonObject look(String id) {
        return object("{\"id\":\"" + id + "\",\"priority\":1,\"when\":\"true\",\"components\":[],\"particleLayers\":[]}");
    }

    private static MenuDefinitionData menu(int looks) {
        JsonObject menu = object("{\"offset\":[0,0,3],\"components\":[]}");
        JsonArray variants = new JsonArray();
        for (int index = 0; index < looks; index++) {
            variants.add(look("look" + index));
        }
        menu.add("variants", variants);
        return DocumentParsers.parseJson("menu", menu.toString(), MenuDefinitionData.class);
    }

    private static JsonObject object(String raw) {
        return JsonParser.parseString(raw).getAsJsonObject();
    }

    private static Set<String> document(Class<? extends Record> type) {
        Set<String> names = components(type);
        names.add("preset");
        return names;
    }

    private static Set<String> components(Class<? extends Record> type) {
        return Arrays.stream(type.getRecordComponents()).map(component -> component.getName())
            .collect(Collectors.toCollection(TreeSet::new));
    }

    private static Set<String> names(JsonObject properties) {
        return new TreeSet<>(properties.keySet());
    }

    private static JsonObject properties(JsonObject definitions, String name) {
        return definitions.getAsJsonObject(name).getAsJsonObject("properties");
    }

    private static List<String> serialized(Enum<?>[] values) {
        return Arrays.stream(values).map(value -> value.name().toLowerCase(Locale.ROOT)).toList();
    }

    private static List<String> strings(JsonArray array) {
        return array.asList().stream().map(JsonElement::getAsString).toList();
    }

    private static JsonObject read(String name) throws IOException {
        Path file = Path.of(System.getProperty("user.dir"), "schema/" + name + ".schema.json");
        assertTrue(Files.isRegularFile(file), "missing schema " + file);
        return JsonParser.parseString(Files.readString(file)).getAsJsonObject();
    }
}
