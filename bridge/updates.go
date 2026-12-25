package main

import (
	"encoding/base64"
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
	"unicode"
)

const latestAPI = "https://api.github.com/repos/BearRocker/GlucoPulse/releases/latest"
const releaseLimit = 1024 * 1024

var versionPattern = regexp.MustCompile(`^(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})(?:-beta\.([1-9][0-9]{0,5}))?$`)

func releaseStatus(installed, latest string) string {
	if !versionPattern.MatchString(installed) || !versionPattern.MatchString(latest) {
		return "ERROR"
	}
	local, remote := versionPattern.FindStringSubmatch(installed)[1:], versionPattern.FindStringSubmatch(latest)[1:]
	for i := range local {
		if i == 3 && local[i] == "" {
			return "CURRENT"
		}
		if i == 3 && remote[i] == "" {
			return "UPDATE " + latest
		}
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

func latestRelease(c *http.Client, beta bool) string {
	url := latestAPI
	if beta {
		url = strings.TrimSuffix(url, "/latest") + "?per_page=30"
	}
	req, _ := http.NewRequest(http.MethodGet, url, nil)
	req.Header.Set("Accept", "application/vnd.github+json")
	req.Header.Set("User-Agent", "GlucoPulse-Link")
	res, err := c.Do(req)
	if err != nil {
		return ""
	}
	defer res.Body.Close()
	if res.StatusCode == 429 || (res.StatusCode == 403 && (res.Header.Get("X-RateLimit-Remaining") == "0" || res.Header.Get("Retry-After") != "")) {
		return "LIMIT"
	}
	if res.StatusCode != http.StatusOK {
		return ""
	}
	b, err := io.ReadAll(io.LimitReader(res.Body, releaseLimit+1))
	type release struct {
		Body       string `json:"body"`
		Tag        string `json:"tag_name"`
		Draft      bool   `json:"draft"`
		Prerelease bool   `json:"prerelease"`
	}
	if err != nil || len(b) > releaseLimit {
		return ""
	}
	var items []release
	if beta {
		if json.Unmarshal(b, &items) != nil {
			return ""
		}
	} else {
		var item release
		if json.Unmarshal(b, &item) != nil {
			return ""
		}
		items = []release{item}
	}
	best, notes := "", ""
	for _, r := range items {
		v := strings.TrimPrefix(r.Tag, "v")
		if r.Draft || !versionPattern.MatchString(v) || r.Prerelease != strings.Contains(v, "-beta.") || (!beta && r.Prerelease) {
			continue
		}
		if best == "" || strings.HasPrefix(releaseStatus(best, v), "UPDATE ") {
			best, notes = v, r.Body
		}
	}
	if best != "" {
		text := []rune(strings.TrimSpace(strings.Map(func(r rune) rune {
			if r != '\n' && (unicode.IsControl(r) || unicode.Is(unicode.Cf, r)) {
				return -1
			}
			return r
		}, notes)))
		if len(text) > 3000 {
			text = append(text[:3000], '…')
		}
		if len(text) > 0 {
			return best + "\t" + base64.StdEncoding.EncodeToString([]byte(string(text)))
		}
	}
	return best
}

func updateResult(installed, metadata string) string {
	version, notes, _ := strings.Cut(metadata, "\t")
	result := releaseStatus(installed, version)
	if strings.HasPrefix(result, "UPDATE ") && notes != "" && !strings.ContainsAny(notes, "\r\n") {
		if _, err := base64.StdEncoding.DecodeString(notes); err == nil {
			return result + "\t" + notes
		}
	}
	return result
}

// Notes are display-only. Downloads still use the validated version and signed manifest.
func checkRelease(installed string, manual bool, file string, now time.Time, fetch func() string) string {
	if !versionPattern.MatchString(installed) {
		return "ERROR"
	}
	if !manual && file != "" {
		if info, err := os.Stat(file); err == nil && info.Mode().IsRegular() && info.Size() <= 16384 {
			age := now.Sub(info.ModTime())
			if age >= 0 && age < 24*time.Hour {
				if data, err := os.ReadFile(file); err == nil {
					if string(data) == "LIMIT" && age < time.Hour {
						return "LIMIT"
					}
					if result := updateResult(installed, string(data)); result != "ERROR" {
						return result
					}
				}
			}
		}
	}
	version := fetch()
	result := updateResult(installed, version)
	if version == "LIMIT" {
		result = "LIMIT"
	}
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
	beta := len(args) == 4 && args[3] == "beta"
	if (!beta && len(args) != 3) || (args[2] != "manual" && args[2] != "auto") {
		fmt.Println("ERROR")
		return
	}
	file := ""
	if base, err := os.UserCacheDir(); err == nil {
		file = filepath.Join(base, "GlucoPulseLink", "latest-version-11")
		if beta {
			file += "-beta"
		}
	}
	c := &http.Client{Timeout: 10 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	fmt.Println(checkRelease(args[1], args[2] == "manual", file, time.Now(), func() string { return latestRelease(c, beta) }))
}
