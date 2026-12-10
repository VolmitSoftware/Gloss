package art.arcane.gloss.interaction;

import com.github.retrooper.packetevents.event.PacketListenerAbstract;
import com.github.retrooper.packetevents.event.PacketListenerPriority;
import com.github.retrooper.packetevents.event.PacketReceiveEvent;
import com.github.retrooper.packetevents.protocol.packettype.PacketType;
import com.github.retrooper.packetevents.protocol.player.InteractionHand;
import com.github.retrooper.packetevents.wrapper.play.client.WrapperPlayClientAttack;
import com.github.retrooper.packetevents.wrapper.play.client.WrapperPlayClientInteractEntity;
import org.bukkit.entity.Player;

import java.util.Optional;

final class InteractionListener extends PacketListenerAbstract {
    private final InteractionHitboxService service;

    InteractionListener(InteractionHitboxService service) {
        super(PacketListenerPriority.HIGH);
        this.service = service;
    }

    @Override
    public void onPacketReceive(PacketReceiveEvent event) {
        boolean attack = event.getPacketType() == PacketType.Play.Client.ATTACK;
        if (!attack && event.getPacketType() != PacketType.Play.Client.INTERACT_ENTITY) {
            return;
        }
        Player player = event.getPlayer();
        if (player == null) {
            return;
        }
        if (attack) {
            int entityId = new WrapperPlayClientAttack(event).getEntityId();
            if (service.target(entityId) != null && service.handleInteract(player, entityId,
                WrapperPlayClientInteractEntity.InteractAction.ATTACK, player.isSneaking(), Optional.empty())) {
                event.setCancelled(true);
            }
            return;
        }
        WrapperPlayClientInteractEntity packet = new WrapperPlayClientInteractEntity(event);
        if (packet.getHand() == InteractionHand.OFF_HAND || service.target(packet.getEntityId()) == null) {
            return;
        }
        boolean sneaking = packet.isSneaking().orElse(player.isSneaking());
        if (service.handleInteract(player, packet.getEntityId(), packet.getAction(), sneaking, packet.getTarget())) {
            event.setCancelled(true);
        }
    }
}
