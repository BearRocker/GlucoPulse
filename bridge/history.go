package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"time"
)

const historyHeader = "X-GlucoPulse-History"
const historyPath = "/sgv.json?count=350"

// Keep the latest reading even when stale. Only older samples are windowed.
func sanitize(items []reading, history bool, now time.Time) ([]byte, string) {
	if len(items) == 0 {
		return []byte("[]"), ""
	}
	if history && len(items) > 350 {
		return nil, "SENSOR"
	}
	if !history {
		items = items[:1]
	}
	for i := range items {
		v := &items[i]
		if v.Date <= 0 || v.Date > 253402300799999 || v.SGV < 20 || v.SGV > 1000 {
			return nil, "SENSOR"
		}
		v.Direction = trend(v.Direction)
	}
	if history {
		slices.SortStableFunc(items, func(a, b reading) int { return int(b.Date - a.Date) })
		items = slices.CompactFunc(items, func(a, b reading) bool { return a.Date == b.Date })
		cutoff := now.Add(-24 * time.Hour).UnixMilli()
		for len(items) > 1 && items[len(items)-1].Date < cutoff {
			items = items[:len(items)-1]
		}
	}
	out, _ := json.Marshal(items)
	return out, ""
}

// Private file written atomically by the Android service. Never refresh the
// observation timestamp or let an old snapshot mask a source outage.
func backup(dir string, now time.Time) []byte {
	f := filepath.Join(dir, "backup.json")
	info, err := os.Stat(f)
	if err != nil || info.Size() > 512 || now.Sub(info.ModTime()) > 90*time.Second || now.Before(info.ModTime()) {
		return nil
	}
	b, err := os.ReadFile(f)
	var v reading
	if err != nil || json.Unmarshal(b, &v) != nil {
		return nil
	}
	age := now.Sub(time.UnixMilli(v.Date))
	if age < 0 || age >= 15*time.Minute {
		return nil
	}
	data, _ := sanitize([]reading{v}, false, now)
	return data
}

func preferBackup(data, alt []byte) bool {
	if len(alt) == 0 {
		return false
	}
	var current, other []reading
	return json.Unmarshal(alt, &other) == nil && len(other) == 1 &&
		(json.Unmarshal(data, &current) != nil || len(current) == 0 || current[0].Date < other[0].Date)
}
