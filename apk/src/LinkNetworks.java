package local.glucopulse.link;

import android.net.*;
import android.os.Handler;
import java.util.HashMap;
import java.util.Map;

// Both callbacks execute on the service's main looper. Observe existing
// physical networks without requesting that Android turn on mobile data.
final class LinkNetworks {
    private final ConnectivityManager manager;
    private final Handler handler;
    private final Runnable changed;
    private final Map<Network,NetworkCapabilities> available = new HashMap<>();
    private Network current;
    private boolean vpn;
    private boolean validated;

    LinkNetworks(ConnectivityManager manager, Handler handler, Runnable changed) {
        this.manager = manager;
        this.handler = handler;
        this.changed = changed;
    }

    private static boolean usable(NetworkCapabilities caps) {
        return caps != null && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED);
    }

    private final ConnectivityManager.NetworkCallback primary = new ConnectivityManager.NetworkCallback() {
        @Override public void onCapabilitiesChanged(Network network, NetworkCapabilities caps) {
            boolean nextVPN = caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN);
            if (network.equals(current) && vpn == nextVPN && validated == usable(caps)) return;
            current = network;
            vpn = nextVPN;
            validated = usable(caps);
            changed.run();
        }
        @Override public void onLost(Network network) {
            if (!network.equals(current)) return;
            current = null;
            validated = false;
            vpn = false;
            changed.run();
        }
    };
    private final ConnectivityManager.NetworkCallback physical = new ConnectivityManager.NetworkCallback() {
        @Override public void onCapabilitiesChanged(Network network, NetworkCapabilities caps) {
            long before = candidate();
            if (usable(caps)) available.put(network,caps);
            else available.remove(network);
            if (before != candidate()) changed.run();
        }
        @Override public void onLost(Network network) {
            if (available.remove(network) != null && vpn) changed.run();
        }
    };

    long candidate() {
        if (!vpn) return 0;
        long other = 0;
        for (Map.Entry<Network,NetworkCapabilities> entry : available.entrySet()) {
            long id = entry.getKey().getNetworkHandle();
            if (entry.getValue().hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) return id;
            other = id;
        }
        return other;
    }
    boolean ready() { return validated; }

    void start() {
        manager.registerDefaultNetworkCallback(primary,handler);
        NetworkRequest request = new NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN).build();
        manager.registerNetworkCallback(request,physical,handler);
    }
    void close() {
        manager.unregisterNetworkCallback(primary);
        manager.unregisterNetworkCallback(physical);
    }
}
