param(
    [string]$Action = 'focus',      # focus | type | click | enter | clear
    [string]$Text = '',
    [int]$X = 0,
    [int]$Y = 0,
    [string]$ProcName = 'MiniA'
)
$src = @'
using System;
using System.Runtime.InteropServices;
public class G2 {
  [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr ex; }
  [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr ex; }
  [StructLayout(LayoutKind.Explicit)] struct UINPUT { [FieldOffset(0)] public uint type; [FieldOffset(4)] public MOUSEINPUT mi; [FieldOffset(4)] public KEYBDINPUT ki; }
  [DllImport("user32.dll")] static extern uint SendInput(uint n, UINPUT[] p, int cb);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern short VkKeyScan(char c);
  [DllImport("user32.dll")] static extern uint MapVirtualKey(uint vk, uint t);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  const uint SC = 0x0008, KU = 0x0002;
  static void Send(ushort vk, bool up) {
    UINPUT u = new UINPUT(); u.type = 1; u.ki.wVk = vk; u.ki.wScan = (ushort)MapVirtualKey(vk, 0);
    u.ki.dwFlags = up ? (SC | KU) : SC;
    SendInput(1, new UINPUT[] { u }, Marshal.SizeOf(typeof(UINPUT)));
  }
  public static void Key(ushort vk) { Send(vk, false); System.Threading.Thread.Sleep(60); Send(vk, true); System.Threading.Thread.Sleep(110); }
  public static void TypeText(string s) {
    foreach (char c in s) {
      short v = VkKeyScan(c); if (v == -1) continue;
      ushort vk = (ushort)(v & 0xFF); bool sh = ((v >> 8) & 1) != 0;
      if (sh) { Send(0x10, false); System.Threading.Thread.Sleep(40); }
      Key(vk);
      if (sh) { Send(0x10, true); System.Threading.Thread.Sleep(40); }
    }
  }
  public static void ClickAt(int x, int y) {
    SetCursorPos(x, y); System.Threading.Thread.Sleep(200);
    int w = GetSystemMetrics(0), h = GetSystemMetrics(1);
    int ax = (int)(x * 65535.0 / (w - 1)), ay = (int)(y * 65535.0 / (h - 1));
    UINPUT d = new UINPUT(); d.type = 0; d.mi.dx = ax; d.mi.dy = ay; d.mi.dwFlags = 0x8002;
    UINPUT u = new UINPUT(); u.type = 0; u.mi.dx = ax; u.mi.dy = ay; u.mi.dwFlags = 0x8004;
    SendInput(1, new UINPUT[] { d }, Marshal.SizeOf(typeof(UINPUT))); System.Threading.Thread.Sleep(140);
    SendInput(1, new UINPUT[] { u }, Marshal.SizeOf(typeof(UINPUT))); System.Threading.Thread.Sleep(400);
  }
  public static string FocusOnly(IntPtr h) {
    ShowWindow(h, 9);
    SetWindowPos(h, IntPtr.Zero, 0, 0, 1024, 768, 0x0040);
    keybd_event(0x12, 0, 0, IntPtr.Zero);   // แกล้งกด ALT เพื่อขอสิทธิ์ foreground
    keybd_event(0x12, 0, 2, IntPtr.Zero);
    System.Threading.Thread.Sleep(150);
    BringWindowToTop(h);
    SetForegroundWindow(h);
    System.Threading.Thread.Sleep(500);
    return "foreground_ok=" + (GetForegroundWindow() == h);
  }
  public static void PostChars(IntPtr h, string s) {
    foreach (char c in s) { PostMessage(h, 0x0102, (IntPtr)c, IntPtr.Zero); System.Threading.Thread.Sleep(60); }
  }
}
'@
Add-Type -TypeDefinition $src -ErrorAction Stop
$p = Get-Process -Name "*$ProcName*" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $p) { Write-Output 'NO-PROC'; exit 1 }
$h = $p.MainWindowHandle
switch ($Action) {
    'focus' { Write-Output ([G2]::FocusOnly($h)) }
    'type'  { [G2]::TypeText($Text); Write-Output "typed:$Text" }
    'post'  { [G2]::PostChars($h, $Text); Write-Output "posted:$Text" }
    'click' { [G2]::ClickAt($X, $Y); Write-Output "clicked:$X,$Y" }
    'enter' { [G2]::Key(0x0D); Write-Output 'enter' }
    'clear' { for ($i = 0; $i -lt 20; $i++) { [G2]::Key(0x08) }; Write-Output 'cleared' }
}
Write-Output 'OK'
