/// What the page is doing that background server work should yield to: a
/// hidden tab. Live position polling and the background document fill read it;
/// the browser keeps [hidden] current.
library;

abstract final class PageActivity {
  /// The tab is in the background, so polling should wait.
  static bool hidden = false;
}
