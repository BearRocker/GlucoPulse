package main

import (
	"crypto/ed25519"
	"crypto/rand"
	"crypto/tls"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"
)

func TestManifest19(t *testing.T) {
	pub, key, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	b := []byte("GlucoPulse 2.0.0\n0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  install.exe\n")
	sig := ed25519.Sign(key, b)
	if signedHash(pub, "2.0.0", "install.exe", b, sig) == "" || signedHash(pub, "2.0.1", "install.exe", b, sig) != "" || signedHash(pub, "2.0.0", "other", b, sig) != "" {
		t.Fatal("manifest binding")
	}
	b[21] ^= 1
	if signedHash(pub, "2.0.0", "install.exe", b, sig) != "" {
		t.Fatal("signature check")
	}
}
func TestLocal19(t *testing.T) {
	for _, ip := range []string{"127.0.0.1", "169.254.1.1", "::1", "100.64.1.2", "8.8.8.8", "host"} {
		if private4(ip) {
			t.Fatal(ip)
		}
	}
	const ip = "100.70.12.1"
	const address = "192.168.10.3"
	dir := t.TempDir()
	write := func(name, b string) {
		t.Helper()
		if err := os.WriteFile(dir+"/"+name, []byte(b), 0600); err != nil {
			t.Fatal(err)
		}
	}
	write("status.json", "{\"Wifi\":\"192.168.10.3\",\"Battery\":94}")
	write("devices.json", "{\"100.70.12.1\":{\"id\":\"known\",\"enabled\":true}}")
	h := &wifiHost{ip: address, dir: dir, identity: func(s string) string { return "known" }, keys: make(map[string]ticket)}
	check := func(s string) bool { return selected(dir+"/devices.json", s, h.identity) }
	api := handleWithInfo(check, func(s string, b bool) ([]byte, string) { return []byte("[]"), "" }, h)
	cfg, e := h.credentials()
	if e != nil {
		t.Fatal(e)
	}
	srv := httptest.NewUnstartedServer(h.authenticated(address, api))
	srv.TLS = cfg
	srv.StartTLS()
	defer srv.Close()
	header := make(http.Header)
	h.offer(ip, header)
	var s session
	s.learn(ip, "known", header.Get("X-GP-Wifi"))
	if s.roots == nil {
		t.Fatal("no credentials")
	}
	tr := &headerTransport{base: &http.Transport{DisableKeepAlives: true, TLSClientConfig: &tls.Config{RootCAs: s.roots, ServerName: certName, MinVersion: tls.VersionTLS13}}, token: s.secret}
	c := &http.Client{Transport: tr, Timeout: 2 * time.Second}
	poll := func(want string) {
		t.Helper()
		_, status := get(c, srv.URL+path)
		if status != want {
			t.Fatalf("status %q, want %q", status, want)
		}
	}
	poll("")
	if tr.reply.Get("X-GP-Wifi") != "" || tr.reply.Get("X-GP-State") != "-1 false 0 EMPTY false" {
		t.Fatal("disclosure")
	}
	tr.widget = "?1,3,0,1,1"
	poll("")
	if tr.reply.Get("X-GP-Widget") != "1,3,0,1,1" {
		t.Fatal("seed")
	}
	tr.widget = "2,24,2,0,1"
	poll("")
	if h.widget("?1,1,0,0,0") != tr.widget || h.widget("1,2,3,4,5") != "" {
		t.Fatal("sync")
	}
	tr.token = ""
	poll("DENIED")
	tr.token = s.secret
	tr.widget = "0,1,0,0,0"
	write("devices.json", "{}")
	poll("DENIED")
	if h.widget("?1,1,0,0,0") != "2,24,2,0,1" {
		t.Fatal("unauthorized write")
	}
}
