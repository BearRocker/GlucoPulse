package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

type syntheticTransport func(*http.Request) (*http.Response, error)

func (f syntheticTransport) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }

func TestPrivacyContract(t *testing.T) {
	for _, tc := range []struct{ name, body, status, expected string }{
		{"latest_only", `[{"sgv":108,"date":1700000000000,"direction":"Flat","device":"private","note":"not shared","extra":{"id":1}},{"sgv":104,"date":1699999700000}]`, "", `[{"date":1700000000000,"sgv":108,"direction":"Flat"}]`},
		{"empty", "[]", "", "[]"},
		{"invalid_json", "invalid", "SENSOR", ""},
		{"too_large", strings.Repeat(" ", 65536) + "[]", "SENSOR", ""},
		{"invalid_date", `[{"sgv":108,"date":0}]`, "SENSOR", ""},
		{"invalid_value", `[{"sgv":0,"date":1700000000000}]`, "SENSOR", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			c := client(nil)
			c.Transport = syntheticTransport(func(r *http.Request) (*http.Response, error) {
				return &http.Response{StatusCode: 200, Body: io.NopCloser(strings.NewReader(tc.body)), Header: make(http.Header), Request: r}, nil
			})
			b, s := get(c, "http://example.invalid"+path)
			if s != tc.status || string(b) != tc.expected {
				t.Fatal("response contract mismatch")
			}
		})
	}
}

func TestRequestContract(t *testing.T) {
	for _, tc := range []struct {
		name, method, uri string
		allowed           bool
		code              int
	}{
		{"reading", "GET", path, true, 200}, {"not_selected", "GET", path, false, 403}, {"unsupported_method", "POST", path, true, 404}, {"other_path", "GET", "/other", true, 404},
	} {
		t.Run(tc.name, func(t *testing.T) {
			calls := 0
			h := handler(func(string) bool { return tc.allowed }, func() ([]byte, string) { calls++; return []byte("[]"), "" })
			w := httptest.NewRecorder()
			h.ServeHTTP(w, httptest.NewRequest(tc.method, tc.uri, nil))
			if w.Code != tc.code {
				t.Fatal("unexpected response")
			}
			if tc.code != 200 {
				if calls != 0 || w.Body.Len() != 0 {
					t.Fatal("unexpected data access")
				}
			} else if calls != 1 || w.Header().Get("Cache-Control") != "no-store" || w.Header().Get("Content-Type") != "application/json" {
				t.Fatal("response policy mismatch")
			}
		})
	}
}
func TestRedirectPolicy(t *testing.T) {
	c := client(nil)
	count := 0
	c.Transport = syntheticTransport(func(r *http.Request) (*http.Response, error) {
		count++
		return &http.Response{StatusCode: 302, Header: http.Header{"Location": []string{"https://example.invalid/next"}}, Body: http.NoBody, Request: r}, nil
	})
	if b, s := get(c, "http://example.invalid"+path); count != 1 || len(b) != 0 || s != "SENSOR" {
		t.Fatal("redirect policy mismatch")
	}
}
