param(
    [string]$Mode = 'login',       # login | enter | keys | click | shot
    [string]$Text = '',
    [int]$X = 0, [int]$Y = 0,
    [string]$ProcName = 'MiniA'
)
$src = @'
using System;
using System.Runtime.InteropServices;
public class Inj {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint f, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern short VkKeyScan(char c);
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    System.Threading.Thread.Sleep(250);
    mouse_event(0x0002, 0, 0, 0, IntPtr.Zero);
    System.Threading.Thread.Sleep(90);
    mouse_event(0x0004, 0, 0, 0, IntPtr.Zero);
    System.Threading.Thread.Sleep(250);
  }
  public static void Type(string s) {
    foreach (char c in s) {
      short v = VkKeyScan(c);
      if (v == -1) continue;
      byte vk = (byte)(v & 0xFF);
      byte shift = (byte)((v >> 8) & 0xFF);
      bool needShift = (shift & 1) != 0;
      if (needShift) keybd_event(0x10, 0, 0, IntPtr.Zero);
      keybd_event(vk, 0, 0, IntPtr.Zero);
      System.Threading.Thread.Sleep(60);
      keybd_event(vk, 0, 2, IntPtr.Zero);
      if (needShift) keybd_event(0x10, 0, 2, IntPtr.Zero);
      System.Threading.Thread.Sleep(90);
    }
  }
  public static void Key(byte vk) {
    keybd_event(vk, 0, 0, IntPtr.Zero);
    System.Threading.Thread.Sleep(70);
    keybd_event(vk, 0, 2, IntPtr.Zero);
    System.Threading.Thread.Sleep(120);
  }
}
'@
Add-Type -TypeDefinition $src -ErrorAction Stop
$p = Get-Process -Name "*$ProcName*" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $p) { Write-Output 'NO-PROC'; exit 1 }
$h = $p.MainWindowHandle
[Inj]::ShowWindow($h, 9) | Out-Null
[Inj]::SetWindowPos($h, [IntPtr]::Zero, 0, 0, 1024, 768, 0x0040) | Out-Null
[Inj]::SetForegroundWindow($h) | Out-Null
Start-Sleep -Milliseconds 700
switch ($Mode) {
    'click' { [Inj]::Click($X, $Y); Write-Output "click $X,$Y" }
    'type'  { [Inj]::Type($Text); Write-Output "type $Text" }
    'key'   { [Inj]::Key([byte]$X); Write-Output "key $X" }
    'clicktype' { [Inj]::Click($X, $Y); Start-Sleep -Milliseconds 400; [Inj]::Type($Text); Write-Output "clicktype $X,$Y '$Text'" }
}
