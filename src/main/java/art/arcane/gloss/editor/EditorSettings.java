package art.arcane.gloss.editor;

import art.arcane.volmlib.util.editor.service.EditorServiceSettings;

import java.util.List;
import java.util.Objects;

/**
 * {@code [editor]} in gloss.toml after the config file clamped and sanitized it. {@code maxProjectMiB} bounds the
 * workspace's images and the uploads waiting for a publish.
 */
public record EditorSettings(EditorServiceSettings service, int maxProjectMiB) {
  public static final String EDITOR_URL = "https://gloss.volmitsoftware.com";
  public static final String RELAY_URL = "wss://gloss-relay-437930007071.us-central1.run.app";
  public static final int PORT = 9799;
  public static final List<String> ALLOWED_ORIGINS = List.of("https://gloss.volmitsoftware.com",
      "https://gloss-editor.web.app", "https://gloss-editor.firebaseapp.com");
  public static final EditorSettings DEFAULT = new EditorSettings(new EditorServiceSettings(true, "", EDITOR_URL, true,
      "127.0.0.1", PORT, "", List.of(), "", "", ALLOWED_ORIGINS, 7, 4 * 1024 * 1024, 8, 20, 10, 64, 20, true, RELAY_URL,
      1, 60, 1024 * 1024, 64), 64);

  public EditorSettings {
    Objects.requireNonNull(service);
  }

  public int maximumProjectBytes() {
    return maxProjectMiB * 1024 * 1024;
  }
}
