// GlucoPulse Link. No host network listener. The only local HTTP request is
// the fixed, read-only request to xDrip+ on Android loopback.
package main

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/netip"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strings"
	"sync"
	"time"

	"tailscale.com/ipn/ipnstate"
	"tailscale.com/tsnet"
)

const port = "18761"
const path = "/sgv.json?count=1"

type reading struct {
	Date      int64  `json:"date"`
	SGV       int    `json:"sgv"`
	Direction string `json:"direction"`
}

func validIP(s string) bool {
	a, e := netip.ParseAddr(s)
	return e == nil && netip.MustParsePrefix("100.64.0.0/10").Contains(a)
}
func peer(st *ipnstate.Status, ip string) string {
	if !validIP(ip) || st == nil || st.Self == nil || st.Self.UserID == 0 {
		return ""
	}
	for _, p := range st.Peer {
		if p.UserID == st.Self.UserID && slices.Contains(p.TailscaleIPs, netip.MustParseAddr(ip)) {
			return string(p.ID)
		}
	}
	return ""
}
func get(client *http.Client, url string) ([]byte, string) {
	res, err := client.Get(url)
	if err != nil {
		return nil, "OFFLINE"
	}
	defer res.Body.Close()
	switch res.StatusCode {
	case 200:
	case 403:
		return nil, "DENIED"
	default:
		return nil, "SENSOR"
	}
	var items []reading
	data, err := io.ReadAll(io.LimitReader(res.Body, 65537))
	if err != nil || len(data) > 65536 || json.Unmarshal(data, &items) != nil {
		return nil, "SENSOR"
	}
	if len(items) == 0 {
		return []byte("[]"), ""
	}
	if items[0].Date <= 0 || items[0].SGV < 20 || items[0].SGV > 1000 || len(items[0].Direction) > 48 {
		return nil, "SENSOR"
	}
	out, _ := json.Marshal(items[:1])
	return out, ""
}
func client(dial func(context.Context, string, string) (net.Conn, error)) *http.Client {
	return &http.Client{Timeout: 10 * time.Second, Transport: &http.Transport{DialContext: dial, DisableKeepAlives: true, MaxResponseHeaderBytes: 16384}, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
}
func handler(allow func(string) bool, fetch func() ([]byte, string)) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		host, _, err := net.SplitHostPort(r.RemoteAddr)
		if err != nil || !allow(host) {
			w.WriteHeader(403)
			return
		}
		if r.Method != "GET" || r.RequestURI != path {
			w.WriteHeader(404)
			return
		}
		data, status := fetch()
		if status != "" {
			w.WriteHeader(502)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "no-store")
		w.Write(data)
	})
}

// The app atomically replaces the selection. Never authorize by IP alone.
func selected(cfg, ip string, identity func(string) string) bool {
	var devices map[string]struct {
		ID      string
		Enabled bool
	}
	data, err := os.ReadFile(cfg)
	if err != nil || json.Unmarshal(data, &devices) != nil {
		return false
	}
	d := devices[ip]
	return d.Enabled && d.ID != "" && identity(ip) == d.ID
}
func serve(s *tsnet.Server, dir string) error {
	lc, err := s.LocalClient()
	if err != nil {
		return err
	}
	cfg := filepath.Join(dir, "devices.json")
	identity := func(ip string) string {
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		defer cancel()
		current, err := lc.Status(ctx)
		if err != nil {
			return ""
		}
		return peer(current, ip)
	}
	check := func(ip string) bool { return selected(cfg, ip, identity) }
	l, err := s.Listen("tcp", ":"+port)
	if err != nil {
		return err
	}
	defer l.Close()
	c := client(nil)
	fmt.Println("READY")
	monitor, cancelMonitor := context.WithCancel(context.Background())
	defer cancelMonitor()
	go func() {
		tick := time.NewTicker(10 * time.Second)
		defer tick.Stop()
		for {
			ctx, cancel := context.WithTimeout(monitor, 3*time.Second)
			st, err := lc.StatusWithoutPeers(ctx)
			cancel()
			if err == nil && st.Self != nil && st.Self.Online && st.BackendState == "Running" {
				fmt.Println("ONLINE")
			} else {
				fmt.Println("RECOVERING")
			}
			select {
			case <-monitor.Done():
				return
			case <-tick.C:
			}
		}
	}()
	go func() {
		sc := bufio.NewScanner(os.Stdin)
		for sc.Scan() {
			ip, ok := strings.CutPrefix(sc.Text(), "PAIR ")
			if ok && validIP(ip) {
				if id := identity(ip); id != "" {
					fmt.Println("VERIFIED", ip, id)
					continue
				}
			}
			fmt.Println("UNKNOWN")
		}
		os.Exit(0)
	}()
	h := handler(check, func() ([]byte, string) { fmt.Println("REQUEST"); return get(c, "http://127.0.0.1:17580"+path) })
	server := http.Server{Handler: h, ReadTimeout: 5 * time.Second, WriteTimeout: 16 * time.Second, MaxHeaderBytes: 4096}
	return server.Serve(l)
}
func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
func run() error {
	phone := runtime.GOOS == "android"
	name := "glucopulse-desktop"
	if phone {
		name = "glucopulse-phone"
	}
	base, err := os.UserConfigDir()
	if err != nil {
		return err
	}
	dir := filepath.Join(base, name)
	if err = os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	var last string
	var mu sync.Mutex
	s := &tsnet.Server{Dir: dir, Hostname: name, UserLogf: func(format string, args ...any) {
		mu.Lock()
		defer mu.Unlock()
		for _, word := range strings.Fields(fmt.Sprintf(format, args...)) {
			if strings.HasPrefix(word, "https://login.tailscale.com/") && word != last {
				last = word
				fmt.Println("LOGIN", word)
			}
		}
	}}
	configureRoutes(s)
	defer s.Close()
	commands := make(chan string, 1)
	if !phone {
		go func() {
			sc := bufio.NewScanner(os.Stdin)
			for sc.Scan() {
				select {
				case commands <- sc.Text():
				default:
				}
			}
			os.Exit(0)
		}()
	}
	_, err = s.Up(context.Background())
	if err != nil {
		return err
	}
	addr, _ := s.TailscaleIPs()
	if !addr.IsValid() {
		return fmt.Errorf("No Tailscale IPv4 address")
	}
	fmt.Println("IP", addr)
	if phone {
		return serve(s, dir)
	}
	lc, err := s.LocalClient()
	if err != nil {
		return err
	}
	c := client(s.Dial)
	for command := range commands {
		tag, ip, ok := strings.Cut(command, " ")
		if !ok {
			continue
		}
		if !validIP(ip) {
			fmt.Println(tag, "ERR PEER")
			continue
		}
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		st, err := lc.Status(ctx)
		cancel()
		if err != nil || st.BackendState != "Running" {
			fmt.Println(tag, "ERR OFFLINE")
			continue
		}
		if peer(st, ip) == "" {
			fmt.Println(tag, "ERR PEER")
			continue
		}
		data, status := get(c, "http://"+ip+":"+port+path)
		if status != "" {
			fmt.Println(tag, "ERR", status)
		} else {
			fmt.Println(tag, "DATA", string(data))
			ctx, cancel := context.WithTimeout(context.Background(), time.Second)
			current, err := lc.Status(ctx)
			cancel()
			if err == nil {
				fmt.Println("ROUTE", tag, route(current, ip))
			}
		}
	}
	return nil
}
