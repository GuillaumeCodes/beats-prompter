# Win32 and screen helpers for the recording kit (dot-sourced by kit.ps1).

if (-not ('KitWin' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class KitWin {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    public static List<string> Windows(uint pid) {
        var list = new List<string>();
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h)) {
                var sb = new StringBuilder(256);
                GetWindowText(h, sb, 256);
                if (sb.Length > 0) list.Add(h.ToInt64() + "|" + sb.ToString());
            }
            return true;
        }, IntPtr.Zero);
        return list;
    }
}
'@
    # Per-monitor DPI awareness (v2) so screen and window coordinates are real pixels.
    [void][KitWin]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function Get-KitScreens {
    $i = 0
    foreach ($s in [System.Windows.Forms.Screen]::AllScreens) {
        $i++
        [pscustomobject]@{ Index = $i; X = $s.Bounds.X; Y = $s.Bounds.Y; Width = $s.Bounds.Width; Height = $s.Bounds.Height; Primary = $s.Primary }
    }
}

function Get-KitScreen([int]$Index) {
    $all = @(Get-KitScreens)
    $i = [Math]::Min([Math]::Max($Index, 1), $all.Count)
    $all[$i - 1]
}

function Set-KitWindow([IntPtr]$Handle, [int]$X, [int]$Y, [int]$Width, [int]$Height) {
    [void][KitWin]::ShowWindow($Handle, 9)
    # Twice: the first move can be rescaled when the window lands on a monitor with a different DPI.
    1..2 | ForEach-Object { [void][KitWin]::SetWindowPos($Handle, [IntPtr]::Zero, $X, $Y, $Width, $Height, 0x0044) }
}

function Set-KitWindowTop([IntPtr]$Handle) {
    # HWND_TOP with NOMOVE | NOSIZE | SHOWWINDOW: raise the window above other normal windows without moving it.
    [void][KitWin]::SetWindowPos($Handle, [IntPtr]::Zero, 0, 0, 0, 0, 0x0043)
}

function Get-KitWindowRect([IntPtr]$Handle) {
    $r = New-Object KitWin+RECT
    [void][KitWin]::GetWindowRect($Handle, [ref]$r)
    [pscustomobject]@{ X = $r.Left; Y = $r.Top; Width = ($r.Right - $r.Left); Height = ($r.Bottom - $r.Top) }
}

function Close-KitWindowByTitle([int]$ProcessId, [string]$TitlePattern) {
    foreach ($w in [KitWin]::Windows([uint32]$ProcessId)) {
        $h, $t = $w -split '\|', 2
        if ($t -like $TitlePattern) { [void][KitWin]::PostMessage([IntPtr][int64]$h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero); return $true }
    }
    return $false
}

function Show-KitScreenNumbers([int]$Seconds = 5) {
    $forms = foreach ($s in Get-KitScreens) {
        $f = [System.Windows.Forms.Form]::new()
        $f.FormBorderStyle = 'None'
        $f.StartPosition = 'Manual'
        $f.TopMost = $true
        $f.ShowInTaskbar = $false
        $f.BackColor = [System.Drawing.Color]::FromArgb(11, 31, 51)
        $f.Bounds = [System.Drawing.Rectangle]::new($s.X, $s.Y, $s.Width, $s.Height)
        $l = [System.Windows.Forms.Label]::new()
        $l.Dock = 'Fill'
        $l.TextAlign = 'MiddleCenter'
        $l.ForeColor = [System.Drawing.Color]::FromArgb(242, 169, 59)
        $l.Font = [System.Drawing.Font]::new('Segoe UI', 120, [System.Drawing.FontStyle]::Bold)
        $l.Text = "Screen $($s.Index)"
        $f.Controls.Add($l)
        $f.Show()
        $f
    }
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
    foreach ($f in $forms) { $f.Close(); $f.Dispose() }
}
