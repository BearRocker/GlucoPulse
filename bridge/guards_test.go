package main

import (
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestBudget(t *testing.T) {
	var gate limits
	now := time.Now()
	for i := 0; i < 5; i++ {
		ip := fmt.Sprint(i)
		if !gate.enter(ip, now) || !gate.enter(ip, now) || gate.enter(ip, now) {
			t.Fatal("per-device limit")
		}
	}
	if gate.enter("sixth", now) {
		t.Fatal("global limit")
	}
	gate.leave("1")
	if !gate.enter("sixth", now) {
		t.Fatal("slot not released")
	}
	var rolling limits
	for i := 0; i < 10; i++ {
		if !rolling.enter("a", now) || !rolling.charge("a") {
			t.Fatal("early limit")
		}
		rolling.leave("a")
	}
	if rolling.enter("a", now.Add(59*time.Second)) || !rolling.enter("b", now) || !rolling.enter("a", now.Add(61*time.Second)) {
		t.Fatal("rolling window")
	}
}
func TestBusyResponse(t *testing.T) {
	calls := 0
	h := handler(func(string) bool { return true }, func() ([]byte, string) { calls++; return []byte("[]"), "" })
	for i := 1; i <= 11; i++ {
		r := httptest.NewRequest("GET", path, nil)
		w := httptest.NewRecorder()
		h.ServeHTTP(w, r)
		if i <= 10 && w.Code != 200 || i == 11 && (w.Code != 429 || w.Body.Len() != 0) {
			t.Fatalf("request %d: %d", i, w.Code)
		}
	}
	if calls != 10 {
		t.Fatal("unexpected sensor request")
	}
}
func TestLoginAndTrend(t *testing.T) {
	if !validLogin("https://login.tailscale.com/a/example") {
		t.Fatal("login rejected")
	}
	for _, s := range []string{"http://login.tailscale.com/a/example", "https://example.org/a/test", "https://login.tailscale.com:8443/a/test", "diagnostic text", "https://login.tailscale.com/with space"} {
		if validLogin(s) {
			t.Fatal("unexpected login accepted")
		}
	}
	for _, s := range []string{"DoubleDown", "SingleDown", "FortyFiveDown", "Flat", "FortyFiveUp", "SingleUp", "DoubleUp"} {
		if trend(s) != s {
			t.Fatal("trend lost")
		}
	}
	if trend("NONE") != "" || trend("unknown") != "" {
		t.Fatal("unexpected trend")
	}
}
func TestSourceRetry(t *testing.T) {
	for _, tc := range []struct {
		name   string
		code   int
		body   string
		status string
	}{
		{"recovered", 200, `[{"date":123,"sgv":109,"direction":"unknown"}]`, ""},
		{"http", 500, "", "SOURCEHTTP"},
		{"invalid", 200, "invalid", "SENSOR"},
		{"offline", 0, "", "SOURCE"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			c := client(nil)
			calls := 0
			c.Transport = syntheticTransport(func(r *http.Request) (*http.Response, error) {
				calls++
				if r.URL.String() != "http://127.0.0.1:17580"+path {
					t.Fatal("unexpected URL")
				}
				if calls == 1 || tc.code == 0 {
					return nil, io.EOF
				}
				return &http.Response{StatusCode: tc.code, Body: io.NopCloser(strings.NewReader(tc.body)), Header: make(http.Header), Request: r}, nil
			})
			b, s := sourceReader(c, 0)()
			if calls != 2 || s != tc.status {
				t.Fatalf("calls=%d, status=%s", calls, s)
			}
			if s == "" && string(b) != `[{"date":123,"sgv":109,"direction":""}]` {
				t.Fatal("trend handling")
			}
		})
	}
}
