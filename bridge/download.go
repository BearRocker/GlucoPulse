package main

import (
	"crypto/ed25519"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"fmt"
	"io"
	"net/http"
	"os"
	"runtime"
	"strings"
	"time"
)

const releaseKey = "1yDwymDg4AMBtKBJ8Ev+tDtpHnqecCLAnrT5GbCq3cs="
const downloads = "https://github.com/BearRocker/GlucoPulse/releases/download/v"

func signedHash(key ed25519.PublicKey, version, name string, body, sig []byte) string {
	if !ed25519.Verify(key, body, sig) {
		return ""
	}
	lines := strings.Split(string(body), "\n")
	if lines[0] != "GlucoPulse "+version {
		return ""
	}
	for _, line := range lines[1:] {
		digest, file, ok := strings.Cut(line, "  ")
		if !ok || file != name || len(digest) != 64 {
			continue
		}
		if _, e := hex.DecodeString(digest); e == nil {
			return digest
		}
	}
	return ""
}
func downloadUpdate(args []string) bool {
	if len(args) != 3 || !strings.HasPrefix(releaseStatus(args[1], args[2]), "UPDATE ") {
		return false
	}
	version := args[2]
	name := map[string]string{"windows": "GlucoPulse-Setup.exe", "darwin": "GlucoPulse-macOS.dmg", "android": "GlucoPulse-Link.apk"}[runtime.GOOS]
	if name == "" {
		return false
	}
	c := &http.Client{Timeout: 4 * time.Minute, CheckRedirect: func(r *http.Request, via []*http.Request) error {
		if len(via) > 4 || r.URL.Scheme != "https" || r.URL.User != nil || r.URL.Host != "release-assets.githubusercontent.com" {
			return http.ErrUseLastResponse
		}
		return nil
	}}
	base := downloads + version + "/"
	read := func(file string) []byte {
		r, e := c.Get(base + file)
		if e != nil {
			return nil
		}
		defer r.Body.Close()
		if r.StatusCode != 200 {
			return nil
		}
		b, e := io.ReadAll(io.LimitReader(r.Body, 4097))
		if e != nil || len(b) > 4096 {
			return nil
		}
		return b
	}
	key, _ := base64.StdEncoding.DecodeString(releaseKey)
	expected := signedHash(key, version, name, read("GlucoPulse.txt"), read("GlucoPulse.sig"))
	if expected == "" {
		return false
	}
	r, e := c.Get(base + name)
	if e != nil {
		return false
	}
	defer r.Body.Close()
	if r.StatusCode != 200 || r.ContentLength < 1 || r.ContentLength > 256<<20 {
		return false
	}
	f, e := os.CreateTemp(".", "update-")
	if e != nil {
		return false
	}
	defer os.Remove(f.Name())
	defer f.Close()
	h := sha256.New()
	var total int64
	last := -1
	buf := make([]byte, 128<<10)
	for {
		n, err := r.Body.Read(buf)
		if n > 0 {
			total += int64(n)
			if total > r.ContentLength {
				return false
			}
			h.Write(buf[:n])
			if _, e = f.Write(buf[:n]); e != nil {
				return false
			}
			percent := int(100 * total / r.ContentLength)
			if percent != last {
				fmt.Println(percent)
				last = percent
			}
		}
		if err == io.EOF {
			break
		}
		if err != nil {
			return false
		}
	}
	if f.Close() != nil || total != r.ContentLength || hex.EncodeToString(h.Sum(nil)) != expected {
		return false
	}
	return os.Rename(f.Name(), name) == nil
}
