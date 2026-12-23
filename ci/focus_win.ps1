param([string]$Name = 'SvrField')
$src = @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class Foc {
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
  delegate bool EnumWindowsProc(IntPtr h, IntPtr p);
  static uint _pid; static IntPtr _found = IntPtr.Zero;
  static bool OnTop(IntPtr h, IntPtr p) {
    uint pid; GetWindowThreadProcessId(h, out pid);
    if (pid == _pid) {
      int n = GetWindowTextLength(h);
      if (n > 0 && _found == IntPtr.Zero) _found = h;
    }
    return true;
  }
  public static string Do(uint pid) {
    _pid = pid; _found = IntPtr.Zero;
    EnumWindows(new EnumWindowsProc(OnTop), IntPtr.Zero);
    if (_found == IntPtr.Zero) return "NO-WINDOW";
    ShowWindow(_found, 9);
    BringWindowToTop(_found);
    SetForegroundWindow(_found);
    StringBuilder sb = new StringBuilder(260);
    GetWindowText(_found, sb, 260);
    return "FOCUSED " + sb.ToString();
  }
}
'@
try { Add-Type -TypeDefinition $src -ErrorAction Stop } catch { Write-Output 'ADDTYPE-FAIL'; exit 2 }
$p = Get-Process -Name "*$Name*" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $p) { Write-Output 'NO-PROC'; exit 1 }
Write-Output ([Foc]::Do([uint32]$p.Id))
