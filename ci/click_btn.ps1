param([int]$ProcessId, [string]$Text = 'Start')
$src = @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Clk {
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumWindowsProc cb, IntPtr p);
  [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  delegate bool EnumWindowsProc(IntPtr h, IntPtr p);
  static string Txt(IntPtr h) {
    int n = GetWindowTextLength(h); if (n <= 0) return null;
    var sb = new StringBuilder(n + 2); GetWindowText(h, sb, sb.Capacity); return sb.ToString();
  }
  public static int Click(uint pid, string want) {
    int cnt = 0;
    string w = want.Replace("&", "").Trim().ToLower();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        EnumChildWindows(h, (c, l2) => {
          var t = Txt(c);
          if (t != null && t.Replace("&", "").Trim().ToLower() == w) { PostMessage(c, 0x00F5, IntPtr.Zero, IntPtr.Zero); cnt++; }
          return true;
        }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return cnt;
  }
}
'@
try { Add-Type -TypeDefinition $src -ErrorAction Stop } catch { Write-Output 'ADDTYPE-FAIL'; exit 2 }
try { $n = [Clk]::Click([uint32]$ProcessId, $Text); Write-Output ("CLICKED=" + $n) } catch { Write-Output ('ERR ' + $_.Exception.Message) }
