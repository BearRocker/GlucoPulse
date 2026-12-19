using System;
using System.Drawing;
using System.Drawing.Drawing2D;

// A 16-unit grid keeps the decimal and arrows aligned at standard taskbar size.
internal static class TrayReading {
    static readonly string[] digits = {
        "111101101101101101111", "010110010010010010111",
        "111001001111100100111", "111001001111001001111",
        "101101101111001001001", "111100100111001001111",
        "111100100111101101111", "111001001010010010010",
        "111101101111101101111", "111101101111001001111"
    };

    internal static Bitmap Draw(string reading, Color background, Brush foreground) {
        var bitmap = new Bitmap(64, 64);
        using var g = Graphics.FromImage(bitmap);
        g.Clear(background);
        g.ScaleTransform(4, 4);
        var parts = reading.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length == 0 || parts[0] == "—") {
            g.FillRectangle(foreground, 4, 7, 8, 2);
            return bitmap;
        }
        var number = parts[0];
        var trend = parts.Length > 1 ? parts[1] : "";
        int x = number.Length == 4 ? 1 : 3;
        int y = trend.Length == 0 ? 4 : 1;
        foreach (char ch in number) {
            if (!char.IsAsciiDigit(ch)) {
                g.FillRectangle(foreground, x, y + 6, 1, 2);
                x += 2;
                continue;
            }
            var glyph = digits[ch - '0'];
            for (int i = 0; i < glyph.Length; i++)
                if (glyph[i] == '1') g.FillRectangle(foreground, x + i % 3, y + i / 3, 1, 1);
            x += 4;
        }
        if (trend.Length == 0) return bitmap;
        float angle = trend[0] switch {
            '↑' => -90, '↗' => -45, '↘' => 45, '↓' => 90, _ => 0
        };
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using var pen = new Pen(foreground, 1.15f) { LineJoin = LineJoin.Round };
        for (int i = 0; i < trend.Length; i++) {
            var state = g.Save();
            g.TranslateTransform(trend.Length == 1 ? 8 : 5 + i * 6, 12.5f);
            g.RotateTransform(angle);
            g.DrawLine(pen, -2.6f, 0, 2.6f, 0);
            g.DrawLines(pen, new PointF[]{new(0,-2.4f), new(2.6f,0), new(0,2.4f)});
            g.Restore(state);
        }
        return bitmap;
    }
}
