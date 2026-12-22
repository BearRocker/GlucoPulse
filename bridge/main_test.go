package main

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"os"
	"strings"
	"testing"
	"time"

	"tailscale.com/net/netns"
	"tailscale.com/tsnet"
	"tailscale.com/tstest/integration"
	"tailscale.com/tstest/integration/testcontrol"
	"tailscale.com/types/logger"
)

func TestNetwork(t *testing.T) {
	t.Setenv("TS_NO_LOGS_NO_SUPPORT", "true")
	netns.SetEnabled(false)
	defer netns.SetEnabled(true)
	ctx, cancel := context.WithTimeout(context.Background(), 45*time.Second)
	defer cancel()
	ctl := &testcontrol.Server{DERPMap: integration.RunDERPAndSTUN(t, logger.Discard, "127.0.0.1"), AllNodesSameUser: true, MagicDNSDomain: "test.ts.net"}
	ctl.HTTPTestServer = httptest.NewServer(ctl)
	defer ctl.HTTPTestServer.Close()
	phone := &tsnet.Server{Dir: t.TempDir(), Hostname: "glucopulse-phone", ControlURL: ctl.HTTPTestServer.URL, UserLogf: logger.Discard}
	pc := &tsnet.Server{Dir: t.TempDir(), Hostname: "glucopulse-desktop", ControlURL: ctl.HTTPTestServer.URL, UserLogf: logger.Discard}
	configureRoutes(phone)
	configureRoutes(pc)
	defer phone.Close()
	defer pc.Close()
	if _, err := phone.Up(ctx); err != nil {
		t.Fatal(err)
	}
	st, err := pc.Up(ctx)
	if err != nil {
		t.Fatal(err)
	}
	addr, _ := phone.TailscaleIPs()
	ip, _ := pc.TailscaleIPs()
	if peer(st, addr.String()) == "" {
		t.Fatalf("missing peer, self=%v, peers=%d", st.Self.UserID, len(st.Peer))
	}
	lc, _ := phone.LocalClient()
	second := &tsnet.Server{Dir: t.TempDir(), Hostname: "glucopulse-laptop", ControlURL: ctl.HTTPTestServer.URL, UserLogf: logger.Discard}
	defer second.Close()
	if _, err := second.Up(ctx); err != nil {
		t.Fatal(err)
	}
	ip2, _ := second.TailscaleIPs()
	var id, id2 string
	for (id == "" || id2 == "") && ctx.Err() == nil {
		state, _ := lc.Status(ctx)
		id = peer(state, ip.String())
		id2 = peer(state, ip2.String())
		time.Sleep(100 * time.Millisecond)
	}
	if id == "" || id2 == "" || id == id2 {
		t.Fatal("missing or duplicate peer")
	}
	file := t.TempDir() + "/devices.json"
	selectComputers := func(first bool) {
		t.Helper()
		data, err := json.Marshal(map[string]map[string]any{
			ip.String():  {"id": id, "enabled": first},
			ip2.String(): {"id": id2, "enabled": true},
		})
		if err != nil {
			t.Fatal(err)
		}
		if err = os.WriteFile(file, data, 0600); err != nil {
			t.Fatal(err)
		}
	}
	selectComputers(true)
	var qr pairing
	qr.token = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	qr.until = time.Now().Add(time.Minute)
	if !qr.listen(pc, func(s string) string {
		if s == addr.String() {
			return "phone"
		}
		return ""
	}) {
		t.Fatal("QR listener")
	}
	if !confirmQR(phone, ip.String(), "ABCDEFGHIJKLMNOPQRSTUVWXYZ") || confirmQR(phone, ip.String(), "ABCDEFGHIJKLMNOPQRSTUVWXYZ") {
		t.Fatal("QR round trip or replay")
	}
	fake := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.RequestURI != path {
			w.WriteHeader(404)
			return
		}
		fmt.Fprint(w, `[{"sgv":108,"date":1700000000000,"direction":"Flat","device":"hidden","aaps":"not shared"}]`)
	}))
	defer fake.Close()
	l, err := phone.Listen("tcp", ":"+port)
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()
	allow := func(remote string) bool {
		return selected(file, remote, func(ip string) string { state, _ := lc.Status(ctx); return peer(state, ip) })
	}
	h := handler(allow, func() ([]byte, string) { return get(client(nil), fake.URL+path) })
	go http.Serve(l, h)
	c := client(pc.Dial)
	url := "http://" + addr.String() + ":" + port
	data, status := get(c, url+path)
	if status != "" || string(data) != `[{"date":1700000000000,"sgv":108,"direction":"Flat"}]` {
		t.Fatalf("%s %s", status, data)
	}
	res, err := c.Get(url + "/other")
	if err != nil || res.StatusCode != 404 {
		t.Fatal("unexpected route", err)
	}
	res.Body.Close()
	other := client(second.Dial)
	if _, status := get(other, url+path); status != "" {
		t.Fatal("second computer", status)
	}
	state, err := lc.StatusWithoutPeers(ctx)
	if err != nil || state.Self == nil || !state.Self.Online || state.BackendState != "Running" {
		t.Fatal("missing online heartbeat")
	}
	state, err = lc.Status(ctx)
	if err != nil || route(state, ip.String()) == "UNKNOWN" {
		t.Fatal("missing active route")
	}
	selectComputers(false)
	if _, status := get(c, url+path); status != "DENIED" {
		t.Fatal("access not revoked", status)
	}
	if _, status := get(other, url+path); status != "" {
		t.Fatal("second computer after revocation", status)
	}
	req := httptest.NewRequest("GET", path, nil)
	req.RemoteAddr = netip.MustParseAddrPort("100.99.101.12:1000").String()
	w := httptest.NewRecorder()
	h.ServeHTTP(w, req)
	if w.Code != 403 {
		t.Fatal("unpaired peer admitted")
	}
}

func TestSelection(t *testing.T) {
	file := t.TempDir() + "/devices.json"
	lookup := func(ip string) string { return "id" + ip }
	for _, test := range []struct {
		config string
		a, b   bool
	}{
		{`{"a":{"id":"ida","enabled":true},"b":{"id":"idb","enabled":true}}`, true, true},
		{`{"a":{"id":"ida","enabled":false},"b":{"id":"idb","enabled":true}}`, false, true},
		{`{"a":{"id":"other","enabled":true}}`, false, false},
		{"broken", false, false},
	} {
		if err := os.WriteFile(file, []byte(test.config), 0600); err != nil {
			t.Fatal(err)
		}
		if selected(file, "a", lookup) != test.a || selected(file, "b", lookup) != test.b {
			t.Fatal(test.config)
		}
	}
}

func TestRoutePreference(t *testing.T) {
	t.Setenv("GP_PHYSICAL", "0")
	server := new(tsnet.Server)
	configureRoutes(server)
	if server.SystemDial != nil {
		t.Fatal("unexpected override")
	}
	t.Setenv("GP_PHYSICAL", "1")
	t.Setenv("GP_ADAPTER", "Ethernet")
	configureRoutes(server)
	if server.SystemDial == nil || !allowedAdapter("Ethernet") || allowedAdapter("utun4") {
		t.Fatal("wrong network")
	}
	if route(nil, "100.90.10.1") != "UNKNOWN" {
		t.Fatal("unknown route")
	}
}

func TestDesktopProtocol(t *testing.T) {
	const input = "1 100.64.0.1 AUTO\nQR\n2 100.64.0.2 TS\n"
	commands := make(chan string, 1)
	go func() {
		readCommands(strings.NewReader(input), commands)
		close(commands)
	}()
	var got strings.Builder
	for command := range commands {
		fmt.Fprintln(&got, command)
	}
	if got.String() != input {
		t.Fatalf("commands lost or reordered: %q", got.String())
	}
	got.Reset()
	writeResult(&got, "1", nil, "SOURCE", true)
	writeResult(&got, "2", []byte("[]"), "", false)
	if got.String() != "1 ERR SOURCE\nROUTE 1 WIFI\n2 DATA []\n" {
		t.Fatalf("wrong route after source error: %q", got.String())
	}
}
