package main

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const latestAPI = "https://api.github.com/repos/BearRocker/GlucoPulse/releases/latest"
const releaseLimit = 1024 * 1024

var versionPattern = regexp.MustCompile(`^(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})$`)

func releaseStatus(installed, latest string) string {
	if !versionPattern.MatchString(installed) || !versionPattern.MatchString(latest) {
		return "ERROR"
	}
	local, remote := strings.Split(installed, "."), strings.Split(latest, ".")
	for i := range local {
		a, _ := strconv.Atoi(local[i])
		b, _ := strconv.Atoi(remote[i])
		if b > a {
			return "UPDATE " + latest
		}
		if b < a {
			return "CURRENT"
		}
	}
	return "CURRENT"
}

func latestRelease(c *http.Client) string {
	req, _ := http.NewRequest(http.MethodGet, latestAPI, nil)
	req.Header.Set("Accept", "application/vnd.github+json")
	req.Header.Set("User-Agent", "GlucoPulse-Link")
	res, err := c.Do(req)
	if err != nil {
		return ""
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return ""
	}
	b, err := io.ReadAll(io.LimitReader(res.Body, releaseLimit+1))
	var release struct {
		Tag        string `json:"tag_name"`
		Draft      bool   `json:"draft"`
		Prerelease bool   `json:"prerelease"`
	}
	if err != nil || len(b) > releaseLimit || json.Unmarshal(b, &release) != nil || release.Draft || release.Prerelease {
		return ""
	}
	version := strings.TrimPrefix(release.Tag, "v")
	if !versionPattern.MatchString(version) {
		return ""
	}
	return version
}

// The cache holds only a numeric public version, never a URL or release text.
func checkRelease(installed string, manual bool, file string, now time.Time, fetch func() string) string {
	if !versionPattern.MatchString(installed) {
		return "ERROR"
	}
	if !manual && file != "" {
		if info, err := os.Stat(file); err == nil && info.Mode().IsRegular() && info.Size() <= 24 {
			age := now.Sub(info.ModTime())
			if age >= 0 && age < 24*time.Hour {
				if data, err := os.ReadFile(file); err == nil && versionPattern.Match(data) {
					return releaseStatus(installed, string(data))
				}
			}
		}
	}
	version := fetch()
	result := releaseStatus(installed, version)
	if result != "ERROR" && file != "" {
		if os.MkdirAll(filepath.Dir(file), 0700) == nil {
			if tmp, err := os.CreateTemp(filepath.Dir(file), "release-"); err == nil {
				defer os.Remove(tmp.Name())
				_, writeErr := tmp.WriteString(version)
				if tmp.Close() == nil && writeErr == nil {
					_ = os.Rename(tmp.Name(), file)
				}
			}
		}
	}
	return result
}

// Run outside the sensor and Tailscale processes, even when sharing is off.
func updateCommand(args []string) {
	if len(args) != 3 || (args[2] != "manual" && args[2] != "auto") {
		fmt.Println("ERROR")
		return
	}
	file := ""
	if base, err := os.UserCacheDir(); err == nil {
		file = filepath.Join(base, "GlucoPulseLink", "latest-version")
	}
	c := &http.Client{Timeout: 10 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	fmt.Println(checkRelease(args[1], args[2] == "manual", file, time.Now(), func() string { return latestRelease(c) }))
}
