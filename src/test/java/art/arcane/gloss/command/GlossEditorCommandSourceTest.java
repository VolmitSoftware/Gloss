package art.arcane.gloss.command;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.GlossRuntime;
import art.arcane.gloss.locale.GlossLocalization;
import art.arcane.gloss.locale.GlossMessages;
import art.arcane.volmlib.util.localization.MessageArgs;
import art.arcane.volmlib.util.localization.TextKey;
import org.bukkit.command.BlockCommandSender;
import org.bukkit.command.CommandSender;
import org.bukkit.command.ConsoleCommandSender;
import org.bukkit.command.ProxiedCommandSender;
import org.bukkit.command.RemoteConsoleCommandSender;
import org.bukkit.entity.Player;
import org.bukkit.entity.minecart.CommandMinecart;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class GlossEditorCommandSourceTest {
  @Test
  void commandBlocksRconAndFunctionsAreRefusedWhateverTheyHold() {
    for (Class<? extends CommandSender> source : List.of(BlockCommandSender.class, CommandMinecart.class,
        RemoteConsoleCommandSender.class, ProxiedCommandSender.class, CommandSender.class)) {
      for (String command : List.of("pair", "status", "tokens", "revoke")) {
        assertEquals(List.of(GlossMessages.EDITOR_CONSOLE_OR_PLAYER), answered(source, command), source.getSimpleName() + " " + command);
      }
    }
  }

  @Test
  void theConsoleAndPlayersReachTheEditor() {
    for (Class<? extends CommandSender> source : List.of(ConsoleCommandSender.class, Player.class)) {
      assertEquals(List.of(GlossMessages.EDITOR_NOT_RUNNING), answered(source, "pair"), source.getSimpleName());
    }
  }

  /** The messages a source with every permission gets while no editor runs. */
  private static List<TextKey> answered(Class<? extends CommandSender> source, String command) {
    CommandSender sender = mock(source);
    when(sender.hasPermission(anyString())).thenReturn(true);
    Gloss plugin = mock(Gloss.class);
    GlossRuntime runtime = mock(GlossRuntime.class);
    GlossLocalization localization = mock(GlossLocalization.class);
    when(plugin.runtime()).thenReturn(runtime);
    when(runtime.getLocalization()).thenReturn(localization);
    CommandGlossEditor editor = new CommandGlossEditor(plugin);
    switch (command) {
      case "pair" -> editor.pair("", "", "", "", sender);
      case "status" -> editor.status(sender);
      case "tokens" -> editor.tokens(1, sender);
      default -> editor.revoke("all", sender);
    }
    ArgumentCaptor<TextKey> sent = ArgumentCaptor.forClass(TextKey.class);
    verify(localization).send(eq(sender), sent.capture(), any(MessageArgs.class));
    return sent.getAllValues();
  }
}
