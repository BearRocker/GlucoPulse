package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestHistoryWindow(t *testing.T) {
	now := time.Now()
	stamp := now.UnixMilli()
	rows := []reading{{stamp - 300000, 93, "Flat"}, {stamp - 86400001, 120, "Flat"}, {stamp, 108, "unsafe"}, {stamp, 109, "Flat"}}
	b, s := sanitize(rows, true, now)
	var out []reading
	if s != "" || json.Unmarshal(b, &out) != nil || len(out) != 2 || out[0].SGV != 108 || out[0].Direction != "" || out[1].SGV != 93 {
		t.Fatal("filter, ordering, duplicates or trend")
	}
	if _, s := sanitize(make([]reading, 351), true, now); s != "SENSOR" {
		t.Fatal("oversized array")
	}
	if _, s := sanitize([]reading{{stamp, 99, ""}, {stamp - 1, 0, ""}}, true, now); s != "SENSOR" {
		t.Fatal("invalid sample")
	}
}
func TestSnapshot(t *testing.T) {
	dir := t.TempDir()
	file := filepath.Join(dir, "backup.json")
	now := time.Now()
	write := func(age time.Duration) {
		b, _ := json.Marshal(reading{now.Add(-age).UnixMilli(), 110, "Flat"})
		if os.WriteFile(file, b, 0600) != nil || os.Chtimes(file, now, now) != nil {
			t.Fatal("fixture")
		}
	}
	write(time.Minute)
	alt := backup(dir, now)
	if !preferBackup(nil, alt) || preferBackup(alt, alt) || backup(dir, now.Add(91*time.Second)) != nil {
		t.Fatal("invalid priority or TTL")
	}
	for _, age := range []time.Duration{-time.Second, 15 * time.Minute} {
		write(age)
		if backup(dir, now) != nil {
			t.Fatal("bad snapshot age")
		}
	}
}
func TestHistoryNegotiation(t *testing.T) {
	for _, test := range []struct {
		header      string
		allow, want bool
	}{{"", true, false}, {"24", true, true}, {"7", true, false}, {"24", false, false}} {
		called := false
		h := handleSamples(func(string) bool { return test.allow }, func(ip string, wants bool) ([]byte, string) {
			called = true
			if wants != test.want {
				t.Fatal("history negotiation")
			}
			return []byte("[]"), ""
		})
		req := httptest.NewRequest(http.MethodGet, path, nil)
		req.Header.Set(historyHeader, test.header)
		w := httptest.NewRecorder()
		h.ServeHTTP(w, req)
		if called != test.allow || (!test.allow && w.Code != 403) {
			t.Fatal("access control")
		}
	}
}

func TestDayStats(t *testing.T) {
	rows := []reading{{90000000, 180, ""}, {89700000, 108, ""}, {89100000, 72, ""}, {87000000, 108, ""}, {1, 360, ""}}
	b, _ := json.Marshal(rows)
	if got := dayStats(b, "40", "100", 90000000); got != "6.5 4.0 10.0 33% 00:15" {
		t.Fatal(got)
	}
	if dayStats(b, "40", "100", 86999999) != "" {
		t.Fatal("future samples")
	}
}
