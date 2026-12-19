package main

import (
	"context"
	"net"
	"net/netip"
	"os"
	"runtime"
	"tailscale.com/ipn/ipnstate"
	"tailscale.com/net/netns"
	"tailscale.com/tsnet"
	"time"
)

// Use the OS route for each destination, including directly attached LANs.
// SystemDial only controls host TCP connections, not WireGuard or DERP.
func configureRoutes(s *tsnet.Server) {
	netns.SetBindToInterfaceByRoute(func(string, ...any) {}, runtime.GOOS != "darwin")
	if os.Getenv("GP_PHYSICAL") != "1" {
		return
	}
	s.SystemDial = func(ctx context.Context, network, address string) (net.Conn, error) {
		var system net.Dialer
		if network == "tcp" || network == "tcp4" {
			if _, ip := physicalAdapter(); ip != nil {
				preferred := net.Dialer{LocalAddr: &net.TCPAddr{IP: ip}, Timeout: 2 * time.Second}
				if c, err := preferred.DialContext(ctx, network, address); err == nil {
					return c, nil
				}
			}
		}
		return system.DialContext(ctx, network, address)
	}
}

func physicalAdapter() (string, net.IP) {
	interfaces, _ := net.Interfaces()
	for _, iface := range interfaces {
		if iface.Flags&net.FlagUp == 0 || iface.Flags&(net.FlagLoopback|net.FlagPointToPoint) != 0 || len(iface.HardwareAddr) != 6 {
			continue
		}
		if !allowedAdapter(iface.Name) {
			continue
		}
		addresses, _ := iface.Addrs()
		for _, address := range addresses {
			if a, ok := address.(*net.IPNet); ok && a.IP.To4() != nil && a.IP.IsGlobalUnicast() {
				return iface.Name, a.IP.To4()
			}
		}
	}
	return "", nil
}

func allowedAdapter(name string) bool {
	if len(name) > 2 && name[:2] == "en" && name[2] >= '0' && name[2] <= '9' {
		return true
	}
	return name == os.Getenv("GP_ADAPTER") && name != ""
}

func route(st *ipnstate.Status, ip string) string {
	id := peer(st, ip)
	if id == "" {
		return "UNKNOWN"
	}
	for _, p := range st.Peer {
		if string(p.ID) != id {
			continue
		}
		if p.CurAddr != "" {
			endpoint, err := netip.ParseAddrPort(p.CurAddr)
			if err == nil && endpoint.Addr().IsPrivate() {
				addresses, _ := net.InterfaceAddrs()
				for _, a := range addresses {
					if prefix, err := netip.ParsePrefix(a.String()); err == nil && prefix.Contains(endpoint.Addr()) {
						return "LAN"
					}
				}
			}
			return "DIRECT"
		}
		if p.PeerRelay != "" || p.Relay != "" {
			return "RELAY"
		}
	}
	return "UNKNOWN"
}
