package art.arcane.gloss.editor;

import art.arcane.volmlib.util.editor.service.EditorHost.Admin;
import net.luckperms.api.LuckPerms;
import net.luckperms.api.cacheddata.CachedPermissionData;
import net.luckperms.api.model.user.User;
import net.luckperms.api.util.Tristate;
import org.bukkit.Bukkit;
import org.bukkit.OfflinePlayer;
import org.bukkit.configuration.ConfigurationSection;
import org.bukkit.configuration.file.YamlConfiguration;
import org.bukkit.plugin.Plugin;
import org.bukkit.plugin.PluginManager;
import org.bukkit.plugin.RegisteredServiceProvider;
import org.bukkit.plugin.ServicePriority;
import org.bukkit.plugin.ServicesManager;
import org.junit.jupiter.api.Test;
import org.mockito.MockedStatic;
import org.mockito.invocation.InvocationOnMock;

import java.io.InputStreamReader;
import java.io.Reader;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.RETURNS_DEEP_STUBS;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.when;

class BukkitEditorHostTest {
  @Test
  void anOfflinePlayerIsAskedForTheParentsInThePluginFileToo() throws Exception {
    YamlConfiguration plugin = new YamlConfiguration();
    plugin.options().pathSeparator('/');
    try (Reader file = new InputStreamReader(getClass().getResourceAsStream("/plugin.yml"), StandardCharsets.UTF_8)) {
      plugin.load(file);
    }
    ConfigurationSection permissions = plugin.getConfigurationSection("permissions");
    for (String node : List.of(GlossEditor.PAIR, GlossEditor.COMMANDS)) {
      Set<String> parents = permissions.getKeys(false).stream()
          .filter((String name) -> permissions.getBoolean(name + "/children/" + node)).collect(Collectors.toSet());
      assertEquals(parents, Set.copyOf(BukkitEditorHost.BROUGHT_BY.get(node)), node);
    }
  }

  @Test
  void aNoOfLuckPermsWinsOverTheOperatorListAndTheParentNode() {
    assertEquals(Admin.NOT_ADMIN, offline(true, Map.of(GlossEditor.PAIR, Tristate.FALSE)));
    assertEquals(Admin.NOT_ADMIN, offline(false, Map.of(GlossEditor.PAIR, Tristate.FALSE, "gloss.editor", Tristate.TRUE)));
    assertEquals(Admin.ADMIN, offline(true, Map.of()), "nothing set leaves the operator list");
    assertEquals(Admin.ADMIN, offline(false, Map.of("gloss.editor", Tristate.TRUE)));
    assertEquals(Admin.NOT_ADMIN, offline(false, Map.of()));
  }

  /** What an offline player with these nodes in LuckPerms holds. */
  private static Admin offline(boolean operator, Map<String, Tristate> nodes) {
    UUID id = UUID.randomUUID();
    OfflinePlayer player = mock(OfflinePlayer.class);
    when(player.getUniqueId()).thenReturn(id);
    when(player.isOp()).thenReturn(operator);
    LuckPerms luckPerms = mock(LuckPerms.class, RETURNS_DEEP_STUBS);
    User user = mock(User.class, RETURNS_DEEP_STUBS);
    when(luckPerms.getUserManager().loadUser(id)).thenReturn(CompletableFuture.completedFuture(user));
    CachedPermissionData permissions = user.getCachedData().getPermissionData();
    when(permissions.checkPermission(anyString())).thenAnswer((InvocationOnMock call) ->
        nodes.getOrDefault(call.<String>getArgument(0), Tristate.UNDEFINED));
    ServicesManager services = mock(ServicesManager.class);
    when(services.getKnownServices()).thenReturn(Set.of(LuckPerms.class));
    when(services.getRegistration(LuckPerms.class)).thenReturn(new RegisteredServiceProvider<>(LuckPerms.class,
        luckPerms, ServicePriority.Normal, mock(Plugin.class)));
    PluginManager plugins = mock(PluginManager.class);
    when(plugins.isPluginEnabled("LuckPerms")).thenReturn(true);
    try (MockedStatic<Bukkit> bukkit = mockStatic(Bukkit.class)) {
      bukkit.when(() -> Bukkit.getOfflinePlayer(id)).thenReturn(player);
      bukkit.when(Bukkit::getPluginManager).thenReturn(plugins);
      bukkit.when(Bukkit::getServicesManager).thenReturn(services);
      return BukkitEditorHost.offline(id, GlossEditor.PAIR);
    }
  }
}
