package main

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"github.com/skip2/go-qrcode"
	"golang.org/x/net/netutil"
	"math/big"
	"net"
	"net/http"
	"net/netip"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"tailscale.com/tsnet"
	"time"
)

const wifiPort = "18762"
const pairPort = "18763"
const certName = "phone.glucopulse.invalid"

type phoneState struct {
	Wifi      string
	Battery   int
	Charging  bool
	Details   bool
	Expiry    int64
	Backup    bool
	SyncPause bool
}

func state(dir string) phoneState {
	var v phoneState
	data, e := os.ReadFile(filepath.Join(dir, "status.json"))
	if e != nil || json.Unmarshal(data, &v) != nil {
		return phoneState{}
	}
	return v
}
func private4(ip string) bool {
	a, e := netip.ParseAddr(ip)
	return e == nil && a.Is4() && a.IsPrivate()
}
func nearby(ip string) bool {
	if !private4(ip) {
		return false
	}
	addrs, _ := net.InterfaceAddrs()
	for _, addr := range addrs {
		if network, ok := addr.(*net.IPNet); ok && network.IP.To4() != nil && network.IP.IsPrivate() && network.Contains(net.ParseIP(ip)) && !network.IP.Equal(net.ParseIP(ip)) {
			return true
		}
	}
	return false
}

type ticket struct {
	ip, id string
	until  time.Time
}
type wifiHost struct {
	sync.Mutex
	dir, ip, cert string
	pause         string
	keys          map[string]ticket
	identity      func(string) string
}

func (h *wifiHost) offer(ip string, headers http.Header) {
	h.Lock()
	defer h.Unlock()
	if h.ip == "" || h.ip != state(h.dir).Wifi {
		return
	}
	id := h.identity(ip)
	if id == "" || !selected(filepath.Join(h.dir, "devices.json"), ip, func(string) string { return id }) {
		return
	}
	now := time.Now()
	for k, v := range h.keys {
		if !now.Before(v.until) || v.ip == ip {
			delete(h.keys, k)
		}
	}
	token := rand.Text()
	h.keys[token] = ticket{ip, id, now.Add(30 * time.Minute)}
	headers.Set("X-GP-Wifi", h.ip+" "+token+" "+h.cert)
}
func (h *wifiHost) credentials() (*tls.Config, error) {
	pub, key, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		return nil, err
	}
	now := time.Now()
	spec := &x509.Certificate{
		SerialNumber: big.NewInt(1), DNSNames: []string{certName},
		NotBefore: now.Add(-24 * time.Hour), NotAfter: now.AddDate(1, 0, 0),
		KeyUsage: x509.KeyUsageDigitalSignature, ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
	}
	der, err := x509.CreateCertificate(rand.Reader, spec, spec, pub, key)
	if err != nil {
		return nil, err
	}
	h.cert = base64.StdEncoding.EncodeToString(der)
	return &tls.Config{MinVersion: tls.VersionTLS13, Certificates: []tls.Certificate{{Certificate: [][]byte{der}, PrivateKey: key}}}, nil
}

func (h *wifiHost) authenticated(ip string, handler http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h.Lock()
		t, ok := h.keys[r.Header.Get("Authorization")]
		active := h.ip
		h.Unlock()
		if !ok || !time.Now().Before(t.until) || active != ip || state(h.dir).Wifi != ip || h.identity(t.ip) != t.id {
			w.WriteHeader(403)
			return
		}
		r.RemoteAddr = net.JoinHostPort(t.ip, "0")
		handler.ServeHTTP(w, r)
	})
}

func (h *wifiHost) serve(ctx context.Context, handler http.Handler) {
	tick := time.NewTicker(3 * time.Second)
	defer tick.Stop()
	var listener net.Listener
	defer func() {
		if listener != nil {
			listener.Close()
		}
	}()
	for {
		ip := state(h.dir).Wifi
		h.Lock()
		if ip != h.ip {
			if listener != nil {
				listener.Close()
				listener = nil
			}
			h.ip = ""
			h.keys = make(map[string]ticket)
			if private4(ip) {
				cfg, err := h.credentials()
				if err == nil {
					listener, err = net.Listen("tcp4", net.JoinHostPort(ip, wifiPort))
					if err == nil {
						h.ip = ip
						server := http.Server{ReadTimeout: 4 * time.Second, WriteTimeout: 12 * time.Second, MaxHeaderBytes: 4096, Handler: h.authenticated(ip, handler)}
						server.SetKeepAlivesEnabled(false)
						go server.Serve(tls.NewListener(netutil.LimitListener(listener, 8), cfg))
					}
				}
			}
		}
		h.Unlock()
		select {
		case <-ctx.Done():
			return
		case <-tick.C:
		}
	}
}

type session struct {
	ip, id, wifi, secret string
	roots                *x509.CertPool
	expires              time.Time
}

func (s *session) learn(ip, id, offer string) {
	*s = session{}
	fields := strings.Fields(offer)
	if len(fields) != 3 || !private4(fields[0]) || len(fields[1]) != 26 {
		return
	}
	der, e := base64.StdEncoding.DecodeString(fields[2])
	if e != nil {
		return
	}
	cert, e := x509.ParseCertificate(der)
	if e != nil || cert.VerifyHostname(certName) != nil {
		return
	}
	roots := x509.NewCertPool()
	roots.AddCert(cert)
	*s = session{ip, id, fields[0], fields[1], roots, time.Now().Add(29 * time.Minute)}
}

type headerTransport struct {
	base          http.RoundTripper
	token         string
	reply         http.Header
	widget, pause string
}

func (t *headerTransport) RoundTrip(r *http.Request) (*http.Response, error) {
	r.Header.Set("X-GP-Client", "19")
	if t.widget != "" {
		r.Header.Set("X-GP-Widget", t.widget)
	}
	if t.pause != "" {
		r.Header.Set("X-GP-Pause", t.pause)
	}
	if t.token != "" {
		r.Header.Set("Authorization", t.token)
	}
	res, e := t.base.RoundTrip(r)
	if res != nil {
		t.reply = res.Header
	}
	return res, e
}
func (s *session) fetch(c *http.Client, ip, id string, prefer bool, widget, pause string) ([]byte, string, bool, http.Header) {
	if prefer && ip == s.ip && id == s.id && time.Now().Before(s.expires) && nearby(s.wifi) {
		wifi := client(nil)
		wifi.Timeout = 4 * time.Second
		transport := wifi.Transport.(*http.Transport)
		transport.TLSClientConfig = &tls.Config{MinVersion: tls.VersionTLS13, ServerName: certName, RootCAs: s.roots}
		transport.DialContext = (&net.Dialer{Timeout: 900 * time.Millisecond}).DialContext
		tr := &headerTransport{base: transport, token: s.secret, widget: widget, pause: pause}
		wifi.Transport = tr
		data, status := requestSamples(wifi, "https://"+s.wifi+":"+wifiPort+path, false, true)
		if status != "OFFLINE" && status != "DENIED" {
			return data, status, true, tr.reply
		}
	}
	remote := *c
	tr := &headerTransport{base: c.Transport, widget: widget, pause: pause}
	remote.Transport = tr
	data, status := requestSamples(&remote, "http://"+ip+":"+port+path, false, true)
	if status != "OFFLINE" {
		s.learn(ip, id, tr.reply.Get("X-GP-Wifi"))
	}
	return data, status, false, tr.reply
}

// The desktop listens inside tsnet only. Consumption is atomic and short-lived.
type pairing struct {
	sync.Mutex
	token string
	until time.Time
}

func (p *pairing) issue(ip string) {
	p.Lock()
	defer p.Unlock()
	p.token = rand.Text()
	p.until = time.Now().Add(2 * time.Minute)
	img, err := qrcode.Encode("GP19:"+ip+":"+p.token, qrcode.Medium, 300)
	if err == nil {
		fmt.Println("QR", base64.StdEncoding.EncodeToString(img))
	}
}
func (p *pairing) consume(token string) bool {
	p.Lock()
	defer p.Unlock()
	if token == "" || p.token != token || !time.Now().Before(p.until) {
		return false
	}
	p.token = ""
	return true
}
func (p *pairing) listen(s *tsnet.Server, identity func(string) string) bool {
	l, err := s.Listen("tcp", ":"+pairPort)
	if err != nil {
		return false
	}
	server := http.Server{ReadTimeout: 4 * time.Second, WriteTimeout: 5 * time.Second, MaxHeaderBytes: 2048, Handler: http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		host, _, err := net.SplitHostPort(r.RemoteAddr)
		if err != nil || r.Method != "POST" || r.RequestURI != "/pair" || identity(host) == "" || !p.consume(r.Header.Get("Authorization")) {
			w.WriteHeader(403)
			return
		}
		w.WriteHeader(204)
		fmt.Println("PAIRED", host)
	})}
	server.SetKeepAlivesEnabled(false)
	go server.Serve(netutil.LimitListener(l, 5))
	return true
}
func confirmQR(s *tsnet.Server, ip, token string) bool {
	if len(token) != 26 || !validIP(ip) {
		return false
	}
	req, _ := http.NewRequest("POST", "http://"+ip+":"+pairPort+"/pair", nil)
	req.Header.Set("Authorization", token)
	res, err := client(s.Dial).Do(req)
	if err != nil {
		return false
	}
	res.Body.Close()
	return res.StatusCode == 204
}
