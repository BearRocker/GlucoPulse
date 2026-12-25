// GlucoPulse Link. Optional authenticated Wi-Fi listener. The only local HTTP request is
// the fixed, read-only request to xDrip+ on Android loopback.
package main

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"golang.org/x/net/netutil"
	"io"
	"net"
	"net/http"
	"net/netip"
	"os"
	"path/filepath"
	"regexp"
	"runtime"
	"slices"
	"strings"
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
	return requestReading(client, url, false)
}
func requestReading(client *http.Client, url string, local bool) ([]byte, string) {
	return requestSamples(client, url, local, false)
}
func requestSamples(client *http.Client, url string, local, history bool) ([]byte, string) {
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return nil, "OFFLINE"
	}
	if history && !local {
		req.Header.Set(historyHeader, "24")
	}
	res, err := client.Do(req)
	if err != nil {
		return nil, "OFFLINE"
	}
	defer res.Body.Close()
	if local && res.StatusCode != 200 {
		return nil, "SOURCEHTTP"
	}
	switch res.StatusCode {
	case 504:
		return nil, "SOURCEHTTP"
	case 200:
	case 429:
		return nil, "BUSY"
	case 503:
		return nil, "SOURCE"
	case 403:
		return nil, "DENIED"
	default:
		return nil, "SENSOR"
	}
	var items []reading
	limit := 65536
	if history && local {
		limit = 524288
	}
	data, err := io.ReadAll(io.LimitReader(res.Body, int64(limit+1)))
	if err != nil || len(data) > limit || json.Unmarshal(data, &items) != nil {
		return nil, "SENSOR"
	}
	return sanitize(items, history, time.Now())
}
func client(dial func(context.Context, string, string) (net.Conn, error)) *http.Client {
	return &http.Client{Timeout: 10 * time.Second, Transport: &http.Transport{DialContext: dial, DisableKeepAlives: true, MaxResponseHeaderBytes: 16384}, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
}
func handler(allow func(string) bool, fetch func() ([]byte, string)) http.Handler {
	return handleSamples(allow, func(string, bool) ([]byte, string) { return fetch() })
}
func handleSamples(allow func(string) bool, fetch func(string, bool) ([]byte, string)) http.Handler {
	return handleWithInfo(allow, fetch, nil)
}
func handleWithInfo(allow func(string) bool, fetch func(string, bool) ([]byte, string), local *wifiHost) http.Handler {
	var gate limits
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		host, _, err := net.SplitHostPort(r.RemoteAddr)
		if err != nil {
			w.WriteHeader(403)
			return
		}
		if !gate.enter(host, time.Now()) {
			w.WriteHeader(http.StatusTooManyRequests)
			return
		}
		defer gate.leave(host)
		if !allow(host) {
			w.WriteHeader(403)
			return
		}
		if r.Method != "GET" || r.RequestURI != path {
			w.WriteHeader(404)
			return
		}
		if !gate.charge(host) {
			w.WriteHeader(http.StatusTooManyRequests)
			return
		}
		data, status := fetch(host, r.Header.Get(historyHeader) == "24")
		if status == "DENIED" {
			w.WriteHeader(403)
			return
		}
		if local != nil && r.Header.Get("X-GP-Client") == "19" {
			if r.TLS == nil {
				local.offer(host, w.Header())
			}
			if profile := local.widget(r.Header.Get("X-GP-Widget")); profile != "" {
				w.Header().Set("X-GP-Widget", profile)
			}
			info := state(local.dir)
			if pause := local.snooze(r.Header.Get("X-GP-Pause"), info.SyncPause, time.Now().Unix()); pause != "" {
				w.Header().Set("X-GP-Pause", pause)
			}
			if !info.Details {
				info.Battery = -1
				info.Charging = false
				info.Expiry = 0
			}
			source := "WEB"
			if status == "BACKUP" {
				source = "BACKUP"
			} else if status != "" {
				source = "ERROR"
			} else if string(data) == "[]" {
				source = "EMPTY"
			}
			w.Header().Set("X-GP-State", fmt.Sprintf("%d %t %d %s %t", info.Battery, info.Charging, info.Expiry, source, info.Backup))
		}
		if status == "BACKUP" {
			status = ""
		}
		if status == "SOURCEHTTP" {
			w.WriteHeader(504)
			return
		}
		if status == "SOURCE" {
			w.WriteHeader(503)
			return
		}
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
	c.Timeout = 2500 * time.Millisecond
	read := sourceReader(c, 400*time.Millisecond)
	readHistory := sampleReader(c, 400*time.Millisecond, true)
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
			ip, code, qr := strings.Cut(ip, " ")
			if ok && validIP(ip) {
				if id := identity(ip); id != "" && (!qr || confirmQR(s, ip, code)) {
					fmt.Println("VERIFIED", ip, id)
					continue
				}
			}
			fmt.Println("UNKNOWN")
		}
		os.Exit(0)
	}()
	local := &wifiHost{dir: dir, identity: identity}
	h := handleWithInfo(check, func(host string, wantsHistory bool) ([]byte, string) {
		fmt.Println("REQUEST", host)
		var data []byte
		var status string
		enabled := func() bool { _, err := os.Stat(filepath.Join(dir, "history.enabled")); return err == nil }
		if wantsHistory && enabled() {
			data, status = readHistory()
			if status != "" || !enabled() {
				data, status = read()
			}
		} else {
			data, status = read()
		}
		if !check(host) {
			return nil, "DENIED"
		}
		if alt := backup(dir, time.Now()); preferBackup(data, alt) {
			fmt.Println("SOURCE_BACKUP")
			return alt, "BACKUP"
		}
		if status != "" {
			fmt.Println("SOURCE_ERROR", status)
		} else {
			fmt.Println("SOURCE_OK")
		}
		return data, status
	}, local)
	go local.serve(monitor, h)
	server := http.Server{Handler: h, ReadTimeout: 5 * time.Second, WriteTimeout: 16 * time.Second, MaxHeaderBytes: 4096}
	server.SetKeepAlivesEnabled(false)
	return server.Serve(netutil.LimitListener(l, 32))
}
func main() {
	if len(os.Args) > 1 && os.Args[1] == "--download" {
		if !downloadUpdate(os.Args[1:]) {
			fmt.Println("ERROR")
			os.Exit(1)
		}
		fmt.Println("READY")
		return
	}
	if len(os.Args) > 1 && os.Args[1] == "--check-update" {
		updateCommand(os.Args[1:])
		return
	}
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
func readCommands(input io.Reader, commands chan<- string) {
	sc := bufio.NewScanner(input)
	for sc.Scan() {
		commands <- sc.Text()
	}
}

func writeResult(out io.Writer, tag string, data []byte, status string, wifi bool) {
	if status != "" {
		fmt.Fprintln(out, tag, "ERR", status)
	} else {
		fmt.Fprintln(out, tag, "DATA", string(data))
	}
	if wifi {
		fmt.Fprintln(out, "ROUTE", tag, "WIFI")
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
	// Login comes from structured local status, never from log messages.
	s := &tsnet.Server{Dir: dir, Hostname: name, UserLogf: func(string, ...any) {}}
	configureRoutes(s)
	defer s.Close()
	commands := make(chan string, 1)
	if !phone {
		go func() {
			readCommands(os.Stdin, commands)
			os.Exit(0)
		}()
	}
	lc, err := s.LocalClient()
	if err != nil {
		return err
	}
	watch, cancelWatch := context.WithCancel(context.Background())
	done := make(chan struct{})
	go func() {
		defer close(done)
		loginMonitor(watch, func(ctx context.Context) string {
			st, e := lc.StatusWithoutPeers(ctx)
			if e != nil || st == nil || st.BackendState == "Running" {
				return ""
			}
			return st.AuthURL
		}, func(link string) { fmt.Println("LOGIN", link) })
	}()
	_, err = s.Up(context.Background())
	cancelWatch()
	<-done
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
	c := client(s.Dial)
	var link session
	var qr pairing
	listening := false
	validInfo := regexp.MustCompile("^(?:-1|[0-9]{1,3}) (true|false) [0-9]{1,15} (WEB|BACKUP|ERROR|EMPTY) (true|false)$")
	for command := range commands {
		if command == "QR" {
			if !listening {
				listening = qr.listen(s, func(ip string) string {
					ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
					defer cancel()
					st, _ := lc.Status(ctx)
					return peer(st, ip)
				})
			}
			if listening {
				qr.issue(addr.String())
			} else {
				fmt.Println("QRERR")
			}
			continue
		}
		tag, ip, ok := strings.Cut(command, " ")
		ip, mode, _ := strings.Cut(ip, " ")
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
		id := peer(st, ip)
		if id == "" {
			fmt.Println(tag, "ERR PEER")
			continue
		}
		start := time.Now()
		mode, options, _ := strings.Cut(mode, " ")
		low, options, _ := strings.Cut(options, " ")
		high, options, _ := strings.Cut(options, " ")
		keep, options, _ := strings.Cut(options, " ")
		pause, widget, _ := strings.Cut(options, " ")
		if pause == "-" {
			pause = ""
		}
		data, status, wifi, headers := link.fetch(c, ip, id, mode == "AUTO", widget, pause)
		info, profile := headers.Get("X-GP-State"), headers.Get("X-GP-Widget")
		if pause != "" {
			received := headers.Get("X-GP-Pause")
			if received != "none" && !validPause(received, time.Now().Unix()) {
				received = "unavailable"
			}
			fmt.Println("PAUSE", tag, received)
		}
		if widget != "" && widgetPattern.MatchString(profile) {
			fmt.Println("WIDGET", tag, profile)
		}
		if validInfo.MatchString(info) {
			fmt.Println("INFO", tag, time.Since(start).Milliseconds(), info)
		} else {
			fmt.Println("INFO", tag, time.Since(start).Milliseconds(), "-1 false 0 UNKNOWN false")
		}
		writeResult(os.Stdout, tag, data, status, wifi)
		if status == "" {
			chartData(tag, id, low, high, data, keep == "keep")
		}
		if !wifi && status != "OFFLINE" {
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
