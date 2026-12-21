package main

import (
	"context"
	"net/http"
	"net/url"
	"regexp"
	"sync"
	"time"

	"golang.org/x/sync/singleflight"
)

// One sliding window per source address inside this tailnet. Track pending
// authorization too, but only keep the history of authorized requests.
type budget struct {
	active int
	recent []time.Time
}
type limits struct {
	mu    sync.Mutex
	total int
	peers map[string]*budget
}

func (l *limits) enter(ip string, now time.Time) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	if l.total >= 10 {
		return false
	}
	if l.peers == nil {
		l.peers = make(map[string]*budget)
	}
	for key, b := range l.peers {
		for len(b.recent) > 0 && now.Sub(b.recent[0]) >= time.Minute {
			b.recent = b.recent[1:]
		}
		if b.active == 0 && len(b.recent) == 0 {
			delete(l.peers, key)
		}
	}
	b := l.peers[ip]
	if b == nil {
		b = &budget{}
		l.peers[ip] = b
	}
	if b.active >= 2 || len(b.recent) >= 10 {
		return false
	}
	b.active++
	l.total++
	return true
}
func (l *limits) charge(ip string) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	b := l.peers[ip]
	if len(b.recent) >= 10 {
		return false
	}
	b.recent = append(b.recent, time.Now())
	return true
}
func (l *limits) leave(ip string) {
	l.mu.Lock()
	defer l.mu.Unlock()
	b := l.peers[ip]
	b.active--
	l.total--
	if b.active == 0 && len(b.recent) == 0 {
		delete(l.peers, ip)
	}
}

var loginPattern = regexp.MustCompile(`^https://login\.tailscale\.com/[A-Za-z0-9._~/?&=%+:-]+$`)

func validLogin(raw string) bool {
	if len(raw) > 2048 || !loginPattern.MatchString(raw) {
		return false
	}
	u, err := url.Parse(raw)
	return err == nil && u.Scheme == "https" && u.Host == "login.tailscale.com" && u.User == nil
}

func trend(s string) string {
	switch s {
	case "DoubleDown", "SingleDown", "FortyFiveDown", "Flat", "FortyFiveUp", "SingleUp", "DoubleUp":
		return s
	}
	return ""
}

type localResult struct {
	data   []byte
	status string
}

// Share only in-flight work. Never substitute a previous sensor response.
func sourceReader(c *http.Client, pause time.Duration) func() ([]byte, string) {
	return sampleReader(c, pause, false)
}
func sampleReader(c *http.Client, pause time.Duration, history bool) func() ([]byte, string) {
	endpoint := path
	if history {
		endpoint = historyPath
	}
	var group singleflight.Group
	return func() ([]byte, string) {
		v, _, _ := group.Do("reading", func() (any, error) {
			var r localResult
			for attempt := 0; attempt < 2; attempt++ {
				if attempt > 0 {
					time.Sleep(pause)
				}
				r.data, r.status = requestSamples(c, "http://127.0.0.1:17580"+endpoint, true, history)
				if r.status == "" || history {
					break
				}
			}
			if r.status == "OFFLINE" {
				r.status = "SOURCE"
			}
			return r, nil
		})
		r := v.(localResult)
		return r.data, r.status
	}
}

func loginMonitor(ctx context.Context, read func(context.Context) string, emit func(string)) {
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	last := ""
	for {
		link := read(ctx)
		if ctx.Err() != nil {
			return
		}
		if link != last && validLogin(link) {
			emit(link)
			last = link
		}
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		}
	}
}
