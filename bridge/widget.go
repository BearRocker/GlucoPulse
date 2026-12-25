package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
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

// Each reading covers the time until the next sample, excluding gaps over ten minutes.
func dayStats(data []byte, low, high string, now int64) string {
	a, e := strconv.Atoi(low)
	b, f := strconv.Atoi(high)
	var rows []reading
	if e != nil || f != nil || a <= 0 || b <= a || b >= 1000 || json.Unmarshal(data, &rows) != nil {
		return ""
	}
	var duration, inside, previous int64
	count, sum, lo, hi := 0, 0, 1000, 0
	for _, r := range rows {
		if r.Date > now || r.Date < now-86400000 {
			continue
		}
		count++
		sum += r.SGV
		lo = min(lo, r.SGV)
		hi = max(hi, r.SGV)
		gap := previous - r.Date
		if gap > 0 && gap <= 600000 {
			duration += gap
			v := (10*r.SGV + 9) / 18
			if v > a && v < b {
				inside += gap
			}
		}
		previous = r.Date
	}
	if count < 2 {
		return ""
	}
	percent := "—"
	if duration > 0 {
		percent = fmt.Sprintf("%.0f%%", 100*float64(inside)/float64(duration))
	}
	return fmt.Sprintf("%.1f %.1f %.1f %s %02d:%02d", float64(sum)/float64(count)/18, float64(lo)/18, float64(hi)/18, percent, duration/3600000, duration/60000%60)
}
