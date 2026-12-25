package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"time"
)

// The UI creates this private directory on opt-in and removes it to revoke writes.
// Keep a single phone's chart data separate from live readings and alert inputs.
type archive struct {
	Phone [32]byte
	Rows  []reading
}

func mergeHistory(dir, id string, rows []reading, now int64) ([]reading, error) {
	file := filepath.Join(dir, "chart.json")
	var saved archive
	old, err := os.ReadFile(file)
	if err != nil && !os.IsNotExist(err) {
		return nil, err
	}
	if err == nil {
		if err = json.Unmarshal(old, &saved); err != nil {
			return nil, err
		}
	}
	key := sha256.Sum256([]byte(id))
	if saved.Phone == key {
		rows = append(rows, saved.Rows...)
	}
	// A correction from the phone wins over a cached sample with the same timestamp.
	slices.SortStableFunc(rows, func(a, b reading) int { return int(b.Date - a.Date) })
	out := make([]reading, 0, len(rows))
	for _, r := range rows {
		if r.Date < now-30*86400000 || r.Date > now || r.SGV < 20 || r.SGV > 1000 {
			continue
		}
		if len(out) > 0 && out[len(out)-1].Date == r.Date {
			continue
		}
		r.Direction = ""
		out = append(out, r)
		if len(out) == 50000 {
			break
		}
	}
	data, err := json.Marshal(archive{key, out})
	if err != nil || bytes.Equal(old, data) {
		return out, err
	}
	f, err := os.CreateTemp(dir, ".chart-*")
	if err != nil {
		return nil, err
	}
	defer os.Remove(f.Name())
	_, err = f.Write(data)
	closeErr := f.Close()
	if err != nil {
		return nil, err
	}
	if closeErr != nil {
		return nil, closeErr
	}
	return out, os.Rename(f.Name(), file)
}

// Each observation covers the interval up to the next reading. Don't interpolate gaps.
func summary(rows []reading, a, b int, now, hours int64) string {
	var duration, inside, below, above, previous int64
	count, sum, squares, lo, hi, gaps := 0, 0, 0, 1000, 0, 0
	for _, r := range rows {
		if r.Date > now || r.Date < now-hours*3600000 {
			continue
		}
		count++
		sum += r.SGV
		squares += r.SGV * r.SGV
		lo = min(lo, r.SGV)
		hi = max(hi, r.SGV)
		gap := previous - r.Date
		if gap > 600000 {
			gaps++
		} else if gap > 0 {
			duration += gap
			v := (10*r.SGV + 9) / 18
			switch {
			case v <= a:
				below += gap
			case v >= b:
				above += gap
			default:
				inside += gap
			}
		}
		previous = r.Date
	}
	if count < 2 {
		return ""
	}
	percent := func(n int64) string {
		if duration == 0 {
			return "—"
		}
		return fmt.Sprintf("%.0f%%", 100*float64(n)/float64(duration))
	}
	mean := float64(sum) / float64(count)
	cv := 100 * math.Sqrt(max(0, float64(squares)/float64(count)-mean*mean)) / mean
	return fmt.Sprintf("%.1f %.1f %.1f %s %02d:%02d %s %s %.1f%% %d", mean/18, float64(lo)/18, float64(hi)/18, percent(inside), duration/3600000, duration/60000%60, percent(below), percent(above), cv, gaps)
}

func chartData(tag, id, low, high string, data []byte, keep bool) {
	a, e := strconv.Atoi(low)
	b, f := strconv.Atoi(high)
	var rows []reading
	if e != nil || f != nil || a <= 0 || b <= a || b >= 1000 || json.Unmarshal(data, &rows) != nil {
		return
	}
	now := time.Now().UnixMilli()
	spans := []int64{24}
	if keep {
		root, err := os.UserCacheDir()
		if err == nil {
			var merged []reading
			merged, err = mergeHistory(filepath.Join(root, "GlucoPulseLink", "readings"), id, slices.Clone(rows), now)
			if err == nil {
				rows = merged
				spans = append(spans, 72, 168, 336, 720)
				encoded, _ := json.Marshal(rows)
				fmt.Println("ARCHIVE", tag, string(encoded))
			}
		}
		if err != nil {
			fmt.Println("ARCHIVE", tag, "ERROR")
		}
	}
	var stats []string
	for _, span := range spans {
		stats = append(stats, summary(rows, a, b, now, span))
	}
	fmt.Println("STATS", tag, strings.Join(stats, "|"))
}
