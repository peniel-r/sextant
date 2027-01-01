<#
.SYNOPSIS
    Writes dist/sextant-<version>-windows-x64.zip and its SHA-256. With -Install, also copies the program to the
    programs of this user. Publishes nothing.
#>
param([Parameter(Mandatory)] [string] $Exe, [switch] $Install)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$version = (Get-Content "$root/project.json" -Raw | ConvertFrom-Json).version
$name = "sextant-$version-windows-x64"
$folder = "$root/build/package/$name"
Remove-Item "$root/build/package" -Recurse -Force -ErrorAction Ignore
New-Item -ItemType Directory -Force $folder, "$root/dist" | Out-Null
Copy-Item $Exe "$folder/sextant.exe"
Copy-Item "$root/LICENSE", "$root/README.md", "$root/THIRD_PARTY_NOTICES.md" $folder
Copy-Item "$root/icons" $folder -Recurse # Beside the program, as their license wants them to be replaceable
# What the README links to, at the same place, so its links work here too
foreach ($link in [regex]::Matches((Get-Content "$root/README.md" -Raw), '\]\((?!https?:|#)([^)#]+)')) {
    $path = $link.Groups[1].Value
    if (-not (Test-Path "$root/$path")) { throw "README.md links to $path, which does not exist." }
    New-Item -ItemType Directory -Force (Split-Path "$folder/$path") | Out-Null
    Copy-Item "$root/$path" "$folder/$path"
}

$zip = "$root/dist/$name.zip"
Compress-Archive "$folder/*" $zip -Force
$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
Set-Content "$zip.sha256" "$hash  $name.zip"
Write-Host "dist/$name.zip, $([Math]::Round((Get-Item $zip).Length / 1KB)) KB`nSHA-256 $hash"

if ($Install) {
    $to = "$env:LOCALAPPDATA\Programs\sextant"
    if (Get-Process sextant -ErrorAction Ignore | Where-Object Path -eq "$to\sextant.exe") { throw 'Sextant is running. Close it first.' }
    New-Item -ItemType Directory -Force $to | Out-Null
    Copy-Item "$folder/*" $to -Recurse -Force
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Programs'))\Sextant.lnk")
    $link.TargetPath = "$to\sextant.exe"
    $link.Save()
    Write-Host "Installed in $to. It is in the Start menu as Sextant."
}
