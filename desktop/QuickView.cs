using System;
using System.Windows;
using Forms = System.Windows.Forms;

public partial class QuickView : Window {
    long dismissedAt;
    public bool AllowClose { get; set; }

    public QuickView(Action open) {
        InitializeComponent();
        expand.Click += (_, _) => { Hide(); open(); };
        Deactivated += (_, _) => {
            if (keep.IsChecked == true || !IsVisible) return;
            dismissedAt = Environment.TickCount64;
            Hide();
        };
        PreviewKeyDown += (_, e) => { if (e.Key == System.Windows.Input.Key.Escape) Hide(); };
        MouseLeftButtonDown += (_, e) => {
            if (e.ButtonState == System.Windows.Input.MouseButtonState.Pressed) DragMove();
        };
        Closing += (_, e) => {
            if (!AllowClose) { e.Cancel = true; Hide(); }
        };
    }

    public void ToggleAtTray() {
        if (IsVisible) {
            Hide();
            return;
        }
        // Clicking the tray can deactivate this window before MouseClick arrives.
        if (dismissedAt != 0 && Environment.TickCount64 - dismissedAt < 250) return;
        var cursor = Forms.Cursor.Position;
        var area = Forms.Screen.FromPoint(cursor).WorkingArea;
        Show();
        UpdateLayout();
        var dpi = System.Windows.Media.VisualTreeHelper.GetDpi(this);
        double left = area.Left / dpi.DpiScaleX + 8;
        double top = area.Top / dpi.DpiScaleY + 8;
        Left = Math.Clamp(cursor.X / dpi.DpiScaleX - ActualWidth / 2, left,
            Math.Max(left, area.Right / dpi.DpiScaleX - ActualWidth - 8));
        Top = cursor.Y < area.Top + area.Height / 2 ? top :
            Math.Max(top, area.Bottom / dpi.DpiScaleY - ActualHeight - 8);
        Activate();
    }
}
