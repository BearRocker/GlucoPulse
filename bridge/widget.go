package main

import (
	"os"
	"path/filepath"
	"regexp"
)

// Only visual preferences may cross devices: view, hours, palette, delta, statistics.
var widgetPattern = regexp.MustCompile("^[0-2],(1|3|6|12|24),[0-2],[01],[01]$")

func (h *wifiHost) widget(request string) string {
	if request == "" {
		return ""
	}
	seed := request[0] == '?'
	if seed {
		request = request[1:]
	}
	if !widgetPattern.MatchString(request) {
		return ""
	}
	h.Lock()
	defer h.Unlock()
	path := filepath.Join(h.dir, "widget.txt")
	if seed {
		if b, err := os.ReadFile(path); err == nil && widgetPattern.Match(b) {
			return string(b)
		}
	}
	f, err := os.CreateTemp(h.dir, "widget-*")
	if err != nil {
		return ""
	}
	defer os.Remove(f.Name())
	_, err = f.WriteString(request)
	if f.Close() != nil || err != nil || os.Rename(f.Name(), path) != nil {
		return ""
	}
	return request
}
