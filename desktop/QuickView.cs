using System;
using System.Windows;
using Forms = System.Windows.Forms;

public partial class QuickView : Window {
    long dismissedAt;
    public bool AllowClose { get; set; }

    public QuickView(Action open) {
        InitializeComponent();
        adjust.Checked += (_, _) => {
            expand.Visibility = Visibility.Collapsed;
            opacityPanel.Visibility = Visibility.Visible;
            opacityLevel.Focus();
        };
        adjust.Unchecked += (_, _) => {
            opacityPanel.Visibility = Visibility.Collapsed;
            expand.Visibility = Visibility.Visible;
        };
        IsVisibleChanged += (_, _) => { if (!IsVisible) adjust.IsChecked = false; };
        expand.Click += (_, _) => { Hide(); open(); };
        Deactivated += (_, _) => {
            if (keep.IsChecked == true || !IsVisible) return;
            dismissedAt = Environment.TickCount64;
            Hide();
        };
        PreviewKeyDown += (_, e) => {
            if (e.Key != System.Windows.Input.Key.Escape) return;
            e.Handled = true;
            if (adjust.IsChecked == true) adjust.IsChecked = false;
            else Hide();
        };
        MouseLeftButtonDown += (_, e) => {
            if (opacityPanel.IsMouseOver || adjust.IsMouseOver || expand.IsMouseOver || keep.IsMouseOver) return;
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
