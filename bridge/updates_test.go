package main

import (
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestReleaseVersions(t *testing.T) {
	for tag, want := range map[string]string{
		"1.6.99": "CURRENT", "1.7.0": "CURRENT", "1.7.1": "UPDATE 1.7.1",
		"1.10.0": "UPDATE 1.10.0", "2.0.0": "UPDATE 2.0.0",
		"1.8.0-rc.1": "ERROR", "1.8.0\n": "ERROR", "1.8": "ERROR", "01.8.0": "ERROR",
	} {
		if result := releaseStatus("1.7.0", tag); result != want {
			t.Errorf("%q got %s", tag, result)
		}
	}
}
func TestReleaseCache(t *testing.T) {
	file := filepath.Join(t.TempDir(), "cache", "version")
	calls := 0
	fetch := func() string { calls++; return "1.8.0" }
	check := func(manual bool, now time.Time, wantCalls int) {
		if result := checkRelease("1.7.0", manual, file, now, fetch); result != "UPDATE 1.8.0" || calls != wantCalls {
			t.Fatalf("%s calls=%d", result, calls)
		}
	}
	check(false, time.Now(), 1)
	fi, err := os.Stat(file)
	if err != nil {
		t.Fatal(err)
	}
	check(false, fi.ModTime().Add(23*time.Hour), 1)
	check(false, fi.ModTime().Add(24*time.Hour), 2)
	check(true, time.Now(), 3)
	if got := checkRelease("1.7.0", true, file, time.Now(), func() string { return "" }); got != "ERROR" {
		t.Fatal(got)
	}
	check(false, time.Now(), 3)
}
func TestReleaseMetadata(t *testing.T) {
	for _, tc := range []struct {
		code       int
		body, want string
	}{
		{200, `{"tag_name":"v1.10.0","html_url":"https://example.invalid/"}`, "1.10.0"},
		{200, `{"tag_name":"v2.0.0","draft":true}`, ""},
		{200, `{"tag_name":"v2.0.0","prerelease":true}`, ""},
		{200, `{"tag_name":"v1.8.0-beta"}`, ""},
		{200, "invalid", ""}, {200, strings.Repeat(" ", releaseLimit) + `{"tag_name":"v2.0.0"}`, ""},
		{200, `{"tag_name":"v1.10.0","body":"Hi\n!"}`, "1.10.0\tSGkKIQ=="},
		{429, "", "LIMIT"},
		{403, `{"tag_name":"v2.0.0"}`, ""},
	} {
		c := &http.Client{Transport: syntheticTransport(func(r *http.Request) (*http.Response, error) {
			if r.Method != "GET" || r.URL.String() != latestAPI || r.Body != nil || len(r.Header) != 2 {
				t.Fatal("request contract")
			}
			return &http.Response{StatusCode: tc.code, Body: io.NopCloser(strings.NewReader(tc.body)), Header: make(http.Header), Request: r}, nil
		})}
		if got := latestRelease(c, false); got != tc.want {
			t.Fatal(got)
		}
	}
}

func TestBeta(t *testing.T) {
	for _, tc := range [][3]string{
		{"1.10.0-beta.2", "1.10.0-beta.10", "UPDATE 1.10.0-beta.10"},
		{"1.10.0-beta.2", "1.10.0", "UPDATE 1.10.0"},
		{"1.10.0", "1.10.0-beta.3", "CURRENT"},
		{"1.10.0", "1.10.1-alpha.1", "ERROR"},
		{"1.10.0-beta.1", "1.10.1-beta.1", "UPDATE 1.10.1-beta.1"},
		{"1.10.1-beta.1", "1.10.1-beta.1", "CURRENT"},
		{"1.10.1-beta.1", "1.10.1", "UPDATE 1.10.1"},
	} {
		if releaseStatus(tc[0], tc[1]) != tc[2] {
			t.Fatal(tc)
		}
	}
	c := &http.Client{Transport: syntheticTransport(func(r *http.Request) (*http.Response, error) {
		if r.URL.Path != "/repos/BearRocker/GlucoPulse/releases" {
			t.Fatal(r.URL)
		}
		body := "[" + strings.Join([]string{
			`{"tag_name":"v3.0.0-alpha.1","prerelease":true}`,
			`{"tag_name":"v2.0.0-beta.2","prerelease":true,"draft":true}`,
			`{"tag_name":"v1.10.0-beta.2","prerelease":true}`,
			`{"tag_name":"v1.9.0"}`}, ",") + "]"
		return &http.Response{StatusCode: 200, Body: io.NopCloser(strings.NewReader(body))}, nil
	})}
	if got := latestRelease(c, true); got != "1.10.0-beta.2" {
		t.Fatal(got)
	}
}

func TestNotesAndLimit(t *testing.T) {
	file := filepath.Join(t.TempDir(), "notes")
	check := func(s string) string {
		return checkRelease("1.10.0", false, file, time.Now(), func() string { return s })
	}
	if check("LIMIT") != "LIMIT" || check("1.10.1") != "LIMIT" {
		t.Fatal("rate limit")
	}
	past := time.Now().Add(-65 * time.Minute)
	if err := os.Chtimes(file, past, past); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 2; i++ {
		if got := check("1.10.1\tSGkKIQ=="); got != "UPDATE 1.10.1\tSGkKIQ==" {
			t.Fatal(got)
		}
	}
	if updateResult("1.10.1", "1.10.1\tSGkKIQ==") != "CURRENT" {
		t.Fatal("notes without update")
	}
}
