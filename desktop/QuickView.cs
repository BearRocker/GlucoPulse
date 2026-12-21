using System;
using System.Windows;
using Forms = System.Windows.Forms;

public partial class QuickView : Window {
    public bool Locked, Snap, Through;
    [System.Runtime.InteropServices.DllImport("user32.dll",EntryPoint="GetWindowLongW")]
    static extern int ReadStyle(IntPtr window,int index);
    [System.Runtime.InteropServices.DllImport("user32.dll",EntryPoint="SetWindowLongW")]
    static extern int SetStyle(IntPtr window,int index,int style);
    public void SetThrough(bool enabled){
        Through=enabled;
        var handle=new System.Windows.Interop.WindowInteropHelper(this).Handle;
        if(handle==IntPtr.Zero)return;
        int style=ReadStyle(handle,-20);
        SetStyle(handle,-20,enabled && keep.IsChecked==true?style|32:style&~32);
    }
    string PositionKey(Forms.Screen screen)=>"Quick18."+screen.DeviceName.Replace("\\","_");
    static double DropCoordinate(double start,double end,double near,double far){
        if(Math.Abs(end-near)<12 && Math.Abs(end-near)<Math.Abs(start-near))return near;
        if(Math.Abs(end-far)<12 && Math.Abs(end-far)<Math.Abs(start-far))return far;
        return end;
    }
    void SavePosition(Point start){
        var area=Forms.Screen.FromHandle(new System.Windows.Interop.WindowInteropHelper(this).Handle);
        var bounds=area.WorkingArea;
        var dpi=System.Windows.Media.VisualTreeHelper.GetDpi(this);
        if(Snap){
            double l=bounds.Left/dpi.DpiScaleX,t=bounds.Top/dpi.DpiScaleY;
            double r=bounds.Right/dpi.DpiScaleX-ActualWidth,b=bounds.Bottom/dpi.DpiScaleY-ActualHeight;
            Left=DropCoordinate(start.X,Left,l,r);
            Top=DropCoordinate(start.Y,Top,t,b);
        }
        try{Microsoft.Win32.Registry.SetValue(@"HKEY_CURRENT_USER\Software\GlucoPulse",PositionKey(area),new Point(Left,Top).ToString(System.Globalization.CultureInfo.InvariantCulture));}catch{}
    }
    long dismissedAt;
    public bool AllowClose { get; set; }

    public QuickView(Action open) {
        InitializeComponent();
        keep.Click+=(_,_)=>SetThrough(Through);
        SourceInitialized+=(_,_)=>SetThrough(Through);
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
            if (Locked || history.IsMouseOver || opacityPanel.IsMouseOver || adjust.IsMouseOver || expand.IsMouseOver || keep.IsMouseOver) return;
            if (e.ButtonState == System.Windows.Input.MouseButtonState.Pressed) {var start=new Point(Left,Top);DragMove();SavePosition(start);}
        };
        Closing += (_, e) => {
            if (!AllowClose) { e.Cancel = true; Hide(); }
        };
    }

    public void ToggleAtTray() {
        if (Through && keep.IsChecked==true && IsVisible) {SetThrough(false);return;}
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
        try{
            if(Microsoft.Win32.Registry.GetValue(@"HKEY_CURRENT_USER\Software\GlucoPulse",PositionKey(Forms.Screen.FromPoint(cursor)),null) is string saved){
                var pos=Point.Parse(saved);
                Left=Math.Clamp(pos.X,left-8,Math.Max(left-8,area.Right/dpi.DpiScaleX-ActualWidth));
                Top=Math.Clamp(pos.Y,top-8,Math.Max(top-8,area.Bottom/dpi.DpiScaleY-ActualHeight));
            }
        }catch{}
        Activate();
    }
}
