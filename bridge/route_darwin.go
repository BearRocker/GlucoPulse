package main

import (
	"os"
	"tailscale.com/net/netmon"
	"tailscale.com/net/netns"
)

func init() {
	// tsnet has no system TUN of its own. In system mode let macOS route
	// both the UDP listener and relay sockets, including VPN split defaults.
	if os.Getenv("GP_PHYSICAL") != "1" {
		netns.SetEnabled(false)
		return
	}
	name, _ := physicalAdapter()
	if name != "" {
		netmon.UpdateLastKnownDefaultRouteInterface(name)
	}
}
