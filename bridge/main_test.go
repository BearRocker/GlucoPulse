package main

import (
	"context"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"tailscale.com/net/netns"
	"tailscale.com/tsnet"
	"tailscale.com/tstest/integration"
	"tailscale.com/tstest/integration/testcontrol"
	"tailscale.com/types/logger"
	"testing"
	"time"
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
	var id string
	for id == "" && ctx.Err() == nil {
		state, _ := lc.Status(ctx)
		id = peer(state, ip.String())
		time.Sleep(time.Millisecond * 100)
	}
	if id == "" {
		t.Fatal("no pc")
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
		state, _ := lc.Status(ctx)
		return remote == ip.String() && peer(state, remote) == id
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
	req := httptest.NewRequest("GET", path, nil)
	req.RemoteAddr = netip.MustParseAddrPort("100.99.101.12:1000").String()
	w := httptest.NewRecorder()
	h.ServeHTTP(w, req)
	if w.Code != 403 {
		t.Fatal("unpaired peer admitted")
	}
}
