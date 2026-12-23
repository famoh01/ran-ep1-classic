param([int]$ProcessId)
$src = @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Dmp {
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  delegate bool EnumWindowsProc(IntPtr h, IntPtr p);
  static string Txt(IntPtr h) {
    int n = GetWindowTextLength(h); if (n <= 0) return null;
    var sb = new StringBuilder(n + 2); GetWindowText(h, sb, sb.Capacity); return sb.ToString();
  }
  public static string[] All(uint pid) {
    var res = new List<string>();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        var t = Txt(h); if (!string.IsNullOrWhiteSpace(t)) res.Add("[top] " + t);
        EnumChildWindows(h, (c, l2) => { var ct = Txt(c); if (!string.IsNullOrWhiteSpace(ct)) res.Add("[child] " + ct); return true; }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return res.ToArray();
  }
}
'@
try { Add-Type -TypeDefinition $src -ErrorAction Stop } catch { Write-Output 'ADDTYPE-FAIL'; exit 2 }
try { [Dmp]::All([uint32]$ProcessId) | ForEach-Object { Write-Output $_ } } catch { Write-Output ('ERR ' + $_.Exception.Message) }
