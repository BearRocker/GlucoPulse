package main

import (
	"regexp"
	"strconv"
	"strings"
)

var pauseFormat = regexp.MustCompile("^(low|high|rise|fall|stale|empty|source):[0-9]{10}$")

func validPause(s string, now int64) bool {
	if !pauseFormat.MatchString(s) {
		return false
	}
	_, stamp, _ := strings.Cut(s, ":")
	until, _ := strconv.ParseInt(stamp, 10, 64)
	return until > now && until <= now+1800
}

// In memory only. Repeated polls never extend a deadline. An old resume
// cannot cancel a more recent pause on another computer.
func (h *wifiHost) snooze(request string, enabled bool, now int64) string {
	h.Lock()
	defer h.Unlock()
	if !enabled {
		h.pause = ""
		return ""
	}
	if request == "" {
		return ""
	}
	if validPause(request, now) {
		h.pause = request
	}
	if request == "!"+h.pause || !validPause(h.pause, now) {
		h.pause = ""
	}
	if h.pause == "" {
		return "none"
	}
	return h.pause
}
