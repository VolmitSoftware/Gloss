package art.arcane.gloss.editor;

import art.arcane.gloss.editor.sync.EditorWorkspaceFixtures;
import art.arcane.volmlib.util.editor.EditorIdentity;
import art.arcane.volmlib.util.editor.EditorTokens;
import art.arcane.volmlib.util.editor.ListenerSettings;
import art.arcane.volmlib.util.editor.PairingCode;
import art.arcane.volmlib.util.editor.relay.RelaySettings;
import art.arcane.volmlib.util.editor.service.EditorHost;
import art.arcane.volmlib.util.editor.service.EditorService;
import art.arcane.volmlib.util.editor.service.EditorServiceSettings;
import art.arcane.volmlib.util.editor.service.EditorWays;
import art.arcane.volmlib.util.editor.transport.EditorEventSink;
import art.arcane.volmlib.util.editor.transport.EditorEventStream;
import art.arcane.volmlib.util.editor.transport.EditorRequest;
import art.arcane.volmlib.util.editor.transport.EditorRequestHandler;
import art.arcane.volmlib.util.editor.transport.EditorResponse;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.nio.file.Path;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

/** The editor on a temporary data folder. Its ways in open no socket: requests go straight to the handler. */
final class EditorTestServer implements AutoCloseable {
  static final String ORIGIN = "http://127.0.0.1:8800";

  /** A clock tests move by hand. */
  static final class MutableClock extends Clock {
    private volatile Instant now = Instant.parse("2026-11-13T10:00:00Z");

    @Override
    public java.time.ZoneId getZone() {
      return ZoneOffset.UTC;
    }

    @Override
    public Clock withZone(java.time.ZoneId zone) {
      return this;
    }

    @Override
    public Instant instant() {
      return now;
    }

    void advance(Duration duration) {
      now = now.plus(duration);
    }
  }

  /** A host that records what it was told. */
  static final class FakeHost implements EditorHost {
    final List<String> logs = Collections.synchronizedList(new ArrayList<>());
    final List<String> warnings = Collections.synchronizedList(new ArrayList<>());
    final List<String> notices = Collections.synchronizedList(new ArrayList<>());

    @Override
    public String platform() {
      return "paper";
    }

    @Override
    public String minecraftVersion() {
      return "26.3";
    }

    @Override
    public String version() {
      return "3.3.0";
    }

    @Override
    public String serverName() {
      return "Twin Peaks";
    }

    @Override
    public String playerName(UUID player) {
      return "Cooper";
    }

    @Override
    public void log(String line) {
      logs.add(line);
    }

    @Override
    public void warn(String line) {
      warnings.add(line);
    }

    @Override
    public void permission(UUID player, String node, Consumer<Admin> result) {
      result.accept(Admin.ADMIN);
    }

    @Override
    public void notice(Optional<UUID> player, String line) {
      notices.add(line);
    }
  }

  /** A listener that only keeps what would answer its requests. */
  private static final class Ways implements EditorWays {
    private volatile EditorRequestHandler handler;

    @Override
    public Listener listen(ListenerSettings settings, EditorRequestHandler handler) {
      this.handler = handler;
      return new Listener() {
        @Override
        public int port() {
          return settings.port();
        }

        @Override
        public String describe() {
          return "listener";
        }

        @Override
        public void settings(ListenerSettings next) {
        }

        @Override
        public void close() {
        }
      };
    }

    @Override
    public Relay dial(RelaySettings settings, EditorIdentity identity, EditorRequestHandler handler) {
      throw new AssertionError("the tests have no relay");
    }
  }

  record Answer(int status, Map<String, String> headers, JsonObject body) {
    String code() {
      return body.getAsJsonObject("error").get("code").getAsString();
    }
  }

  final Path data;
  final MutableClock clock = new MutableClock();
  final FakeHost host = new FakeHost();
  final EditorService<EditorScope> service;
  private final Ways ways = new Ways();
  private long counter;

  EditorTestServer(Path data) throws Exception {
    this(data, new EditorWorkspaceFixtures.NotesGate());
  }

  EditorTestServer(Path data, EditorWorkspaceFixtures.NotesGate notes) throws Exception {
    this.data = data;
    this.service = GlossEditor.service(data, host, settings(),
        () -> EditorWorkspaceFixtures.detached(data, 64 * 1024 * 1024, notes), clock, ways);
    service.start();
  }

  private static EditorServiceSettings settings() {
    EditorServiceSettings defaults = EditorSettings.DEFAULT.service();
    return new EditorServiceSettings(true, "", "http://127.0.0.1:8800", true, "127.0.0.1", 9799, "", List.of(), "", "",
        List.of(ORIGIN), defaults.tokenDays(), defaults.requestBodyBytes(), defaults.concurrentRequestsPerToken(),
        defaults.requestsPerSecond(), defaults.pairAttemptsPerMinute(), defaults.openConnections(),
        defaults.eventFramesPerSecond(), false, "", 1, 2, 1024 * 1024, 64);
  }

  static EditorTokens.Grant<EditorScope> grant(List<EditorScope> scopes, List<String> folders) {
    return new EditorTokens.Grant<>("laptop", Optional.empty(), scopes, folders, Duration.ofDays(7));
  }

  static EditorTokens.Grant<EditorScope> grant() {
    return grant(GlossEditor.SPEC.scopes().defaults(), List.of());
  }

  /** A pairing link's code for the grant. */
  PairingCode link(EditorTokens.Grant<EditorScope> grant) throws Exception {
    String link = service.pair(grant, true).url();
    return PairingCode.decode(GlossEditor.SPEC.product(), link.substring(link.indexOf("#/pair/") + "#/pair/".length()));
  }

  /** Pairs with every default scope and returns the token. */
  String pair() throws Exception {
    return pair(grant());
  }

  String pair(EditorTokens.Grant<EditorScope> grant) throws Exception {
    PairingCode code = link(grant);
    JsonObject body = new JsonObject();
    body.addProperty("tokenId", code.tokenId());
    body.addProperty("secret", code.secret());
    body.addProperty("client", "Chrome on macOS");
    Answer answer = post("/v1/pair", null, body, false);
    if (answer.status() != 200) {
      throw new IllegalStateException("pairing failed: " + answer.body());
    }
    counter = answer.body().get("counter").getAsLong();
    return answer.body().get("token").getAsString();
  }

  Answer get(String path, String token) throws Exception {
    return get(path, token, Map.of());
  }

  Answer get(String path, String token, Map<String, String> headers) throws Exception {
    return send("GET", path, headers(token, headers), Optional.empty());
  }

  Answer post(String path, String token, JsonObject body, boolean counted) throws Exception {
    return send("POST", path, headers(token, counted ? Map.of("X-Gloss-Counter", Long.toString(++counter)) : Map.of()),
        Optional.of(body.deepCopy()));
  }

  /** A counted post whose answer is still open. */
  CompletableFuture<Answer> posted(String path, String token, JsonObject body) {
    return sent("POST", path, headers(token, Map.of("X-Gloss-Counter", Long.toString(++counter))),
        Optional.of(body.deepCopy()));
  }

  private static Map<String, String> headers(String token, Map<String, String> more) {
    Map<String, String> headers = new HashMap<>(more);
    headers.put("Origin", ORIGIN);
    headers.put(GlossEditor.SPEC.product().peerHeader(), "127.0.0.1");
    if (token != null) {
      headers.put("Authorization", "Bearer " + token);
    }
    return headers;
  }

  private Answer send(String method, String path, Map<String, String> headers, Optional<JsonElement> body)
      throws Exception {
    return sent(method, path, headers, body).get(20, TimeUnit.SECONDS);
  }

  private CompletableFuture<Answer> sent(String method, String path, Map<String, String> headers,
                                         Optional<JsonElement> body) {
    return ways.handler.handle(new EditorRequest(EditorRequest.Transport.DIRECT, method, path, headers, body))
        .thenApply((EditorResponse response) -> new Answer(response.status(), response.headers(),
            response.body().map(JsonElement::getAsJsonObject).orElseGet(JsonObject::new))).toCompletableFuture();
  }

  /** An event stream collecting its frames. */
  Events events(String token) throws Exception {
    Events events = new Events();
    EditorEventStream stream = ways.handler.openEvents(new EditorRequest(EditorRequest.Transport.DIRECT, "GET",
        "/v1/events", headers(token, Map.of()), Optional.empty()), events).toCompletableFuture().get(10, TimeUnit.SECONDS);
    if (stream.response().status() != 200) {
      throw new IllegalStateException("stream refused: " + stream.response().body());
    }
    events.closed = stream.onClose();
    return events;
  }

  static final class Events implements EditorEventSink {
    final LinkedBlockingQueue<JsonObject> frames = new LinkedBlockingQueue<>();
    private volatile Runnable closed = () -> {
    };

    @Override
    public boolean send(JsonObject event) {
      return frames.add(event);
    }

    /** The next frame of this type within the timeout, skipping others; null when none came. */
    JsonObject next(String type, Duration timeout) throws InterruptedException {
      long deadline = System.nanoTime() + timeout.toNanos();
      while (true) {
        long left = deadline - System.nanoTime();
        if (left <= 0) {
          return null;
        }
        JsonObject frame = frames.poll(left, TimeUnit.NANOSECONDS);
        if (frame == null) {
          return null;
        }
        if (frame.get("type").getAsString().equals(type)) {
          return frame;
        }
      }
    }

    @Override
    public void close() {
      closed.run();
    }
  }

  @Override
  public void close() {
    service.close();
  }
}
