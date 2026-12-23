param([Parameter(Mandatory=$true)][string]$Ip,[Parameter(Mandatory=$true)][string]$Pw)
$ErrorActionPreference='Stop'
$enc=[Text.Encoding]::GetEncoding(1252)
$cfgdir=Join-Path (Split-Path $PSScriptRoot -Parent) 'cfg'
$n=0
Get-ChildItem -Path $cfgdir -Filter *.ini | ForEach-Object {
    $p=$_.FullName
    $orig=[IO.File]::ReadAllText($p,$enc)
    $lines=$orig -split "`r`n"
    $changed=$false
    for($i=0;$i -lt $lines.Count;$i++){
        $l=$lines[$i]
        $t=$l.TrimStart()
        if($t.Length -eq 0){ continue }
        if($t.StartsWith('/')){ continue }
        $indent=$l.Substring(0,$l.Length-$t.Length)
        $parts=$t -split '\s+'
        $key=$parts[0].ToLower()
        $hit=$false
        switch($key){
            'server_ip'       { if($parts.Count -ge 2){ $parts[1]=$Ip; $hit=$true } }
            'user_odbc_pass'  { if($parts.Count -ge 2){ $parts[1]=$Pw; $hit=$true } }
            'log_odbc_pass'   { if($parts.Count -ge 2){ $parts[1]=$Pw; $hit=$true } }
            'session_server'  { if($parts.Count -ge 6){ $parts[2]=$Ip; $parts[5]=$Pw; $hit=$true } }
            'agent_server'    { if($parts.Count -ge 3){ $parts[2]=$Ip; $hit=$true } }
            'field_server'    { if($parts.Count -ge 6){ $parts[4]=$Ip; $hit=$true } }
        }
        if($hit){ $lines[$i]=$indent + ($parts -join ' '); $changed=$true }
    }
    if($changed){
        $new=$lines -join "`r`n"
        $new=$new.Replace('YOUR_SERVER_IP',$Ip).Replace('YOUR_DB_PASSWORD',$Pw)
        [IO.File]::WriteAllText($p,$new,$enc); $n++
    }
}
Write-Host ("      แก้ cfg " + $n + " ไฟล์   IP=" + $Ip)
exit 0
