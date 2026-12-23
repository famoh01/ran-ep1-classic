param([string]$Ip='127.0.0.1',[int]$Port,[int]$TimeoutSec=15)
$sw=[Diagnostics.Stopwatch]::StartNew()
while($sw.Elapsed.TotalSeconds -lt $TimeoutSec){
    $c=$null
    try{
        $c=New-Object Net.Sockets.TcpClient
        $a=$c.BeginConnect($Ip,$Port,$null,$null)
        if($a.AsyncWaitHandle.WaitOne(1200) -and $c.Connected){ $c.Close(); exit 0 }
    }catch{}
    finally{ if($c){ try{$c.Close()}catch{} } }
    Start-Sleep -Milliseconds 350
}
exit 1
