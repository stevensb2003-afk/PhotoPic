param(
    [Parameter(Mandatory=$true)][ValidateSet("list","scan","copy")][string]$Action,
    [string]$DeviceName = "",
    [string]$ItemPath = "",
    [string]$DestDir = ""
)

$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$shell = New-Object -ComObject Shell.Application
$thisPC = $shell.Namespace(17)

function Get-DeviceFolder([string]$TargetName) {
    foreach ($item in $thisPC.Items()) {
        if ($item.Name -eq $TargetName) { return $item.GetFolder }
    }
    return $null
}

function Find-ChildItem($Folder, [string]$ChildName) {
    if (-not $Folder) { return $null }
    foreach ($it in $Folder.Items()) {
        if ($it.Name -eq $ChildName) { return $it }
    }
    return $Folder.ParseName($ChildName)
}

if ($Action -eq "list") {
    $devices = @()
    foreach ($item in $thisPC.Items()) {
        if (-not $item.IsFileSystem) {
            $path = [string]$item.Path
            $type = [string]$item.Type
            $isWpdPath = ($path -match "\\\\\?\\(usb|wpdbusenumroot|swd)" -or $path -match "wpdbusenumroot")
            $isMediaType = ($type -match "Portable|Port[aá]til|Phone|Tel[eé]fono|Camera|C[aá]mara|Dispositivo|Imaging|Imagen|MTP|PTP|WPD")
            if ($isWpdPath -or $isMediaType) {
                $devices += @{ Name = [string]$item.Name; Type = $type; Path = $path }
            }
        }
    }
    if ($devices.Count -eq 0) {
        "[]"
    } else {
        ConvertTo-Json -InputObject @($devices) -Compress
    }
    exit 0
}

if ($Action -eq "scan") {
    $devFolder = Get-DeviceFolder $DeviceName
    if (-not $devFolder) { "[]"; exit 0 }
    $results = @()
    $stack = New-Object System.Collections.Stack
    $stack.Push(@{ Folder = $devFolder; Prefix = ""; Depth = 0 })
    while ($stack.Count -gt 0) {
        $curr = $stack.Pop()
        if ($curr.Depth -gt 6) { continue }
        $isRootLevel = [string]::IsNullOrEmpty($curr.Prefix)
        foreach ($child in $curr.Folder.Items()) {
            $name = [string]$child.Name
            $rel = if ($curr.Prefix) { "$($curr.Prefix)/$name" } else { $name }
            if ($child.IsFolder) {
                if ($name -match "^\.|^thumbnails$|^thumbdata") { continue }
                if ($isRootLevel -or $name -match "DCIM|Camera|C[aá]mara|Pictures|Photo|Expert|RAW|\d{3}|Storage|Almacenamiento|Internal|Interno|Phone|Tel|Card|Tarjeta|Slot|SD|CF" -or $curr.Prefix -match "DCIM") {
                    $subFolder = $child.GetFolder
                    if ($subFolder) {
                        $stack.Push(@{ Folder = $subFolder; Prefix = $rel; Depth = ($curr.Depth + 1) })
                    }
                }
            } else {
                $results += @{ Name = $name; Size = [int64]$child.Size; SubPath = $rel }
            }
        }
    }
    if ($results.Count -eq 0) {
        "[]"
    } else {
        ConvertTo-Json -InputObject @($results) -Compress
    }
    exit 0
}

if ($Action -eq "copy") {
    $devFolder = Get-DeviceFolder $DeviceName
    if (-not $devFolder -or -not $DestDir) { exit 1 }
    $parts = $ItemPath.Split("/")
    $curr = $devFolder
    for ($i = 0; $i -lt $parts.Length - 1; $i++) {
        $nextItem = Find-ChildItem $curr $parts[$i]
        if (-not $nextItem) { exit 2 }
        $curr = $nextItem.GetFolder
        if (-not $curr) { exit 2 }
    }
    $targetName = $parts[-1]
    $targetItem = Find-ChildItem $curr $targetName
    $destNS = $shell.Namespace($DestDir)
    if ($targetItem -and $destNS) {
        # 16 = Yes to all, 4 = Hide progress dialog, 1024 = No error UI
        $destNS.CopyHere($targetItem, 1044)
        $expected = Join-Path $DestDir $targetName
        for ($wait = 0; $wait -lt 30; $wait++) {
            if ((Test-Path $expected) -and ((Get-Item $expected).Length -gt 0)) {
                exit 0
            }
            Start-Sleep -Milliseconds 150
        }
    }
    exit 1
}
