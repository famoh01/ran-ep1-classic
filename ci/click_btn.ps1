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
  public static int Total = 0, Matched = 0;
  public static List<string> Seen = new List<string>();
  public static int Click(uint pid, string want) {
    int cnt = 0;
    string w = want.Replace("&", "").Trim().ToLower();
    EnumWindows((h, l) => {
      uint p; GetWindowThreadProcessId(h, out p);
      if (p == pid) {
        Matched++;
        EnumChildWindows(h, (c, l2) => {
          var t = Txt(c);
          if (t != null && t.Trim().Length > 0) {
            var nt = t.Replace("&", "").Trim().ToLower();
            if (Seen.Count < 40 && !Seen.Contains("[" + nt + "]")) Seen.Add("[" + nt + "]");
            if (nt.Contains(w)) { PostMessage(c, 0x00F5, IntPtr.Zero, IntPtr.Zero); cnt++; }
          }
          return true;
        }, IntPtr.Zero);
      }
      return true;
    }, IntPtr.Zero);
    return cnt;
  }
  public static int CountAll() {
    int n = 0;
    EnumWindows((h, l) => { Total++; return true; }, IntPtr.Zero);
    return Total;
  }
}
'@
try { Add-Type -TypeDefinition $src -ErrorAction Stop } catch { Write-Output 'ADDTYPE-FAIL'; exit 2 }
try {
    $null = [Clk]::CountAll()
    $n = [Clk]::Click([uint32]$ProcessId, $Text)
    Write-Output ("TOPPROCS=" + [Clk]::Matched + " ROOTWINS=" + [Clk]::Total)
    Write-Output ("SEEN=" + ([Clk]::Seen -join ' '))
    Write-Output ("CLICKED=" + $n)
} catch { Write-Output ('ERR ' + $_.Exception.Message) }
