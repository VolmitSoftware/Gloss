package art.arcane.gloss.profile;

import org.junit.Test;

import java.nio.charset.StandardCharsets;
import java.util.UUID;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

public class PlayerHeadItemsTest {
  private static final UUID ONLINE = UUID.fromString("069a79f4-44e9-4726-a5be-fca90e38aaf5");
  private static final UUID OFFLINE = UUID.nameUUIDFromBytes("OfflinePlayer:Magic_Psycho".getBytes(StandardCharsets.UTF_8));
  private static final String SKIN = "https://textures.minecraft.net/texture/abc";

  @Test
  public void skinnedProfilesCarryTheirOwner() {
    assertTrue(PlayerHeadItems.carriesOwner(new PlayerHeadProfile(ONLINE, "Notch", SKIN)));
    assertTrue(PlayerHeadItems.carriesOwner(new PlayerHeadProfile(OFFLINE, "Magic_Psycho", SKIN)));
  }

  @Test
  public void skinlessMojangAccountsCarryTheirOwner() {
    assertTrue(PlayerHeadItems.carriesOwner(new PlayerHeadProfile(ONLINE, "Notch", null)));
  }

  @Test
  public void skinlessOfflineProfilesDrawAnUnownedHead() {
    assertFalse(PlayerHeadItems.carriesOwner(new PlayerHeadProfile(OFFLINE, "Magic_Psycho", null)));
    assertFalse(PlayerHeadItems.carriesOwner(new PlayerHeadProfile(OFFLINE, "Magic_Psycho", " ")));
    assertFalse(PlayerHeadItems.carriesOwner(null));
  }
}
