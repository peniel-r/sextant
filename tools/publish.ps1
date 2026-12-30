<#
.SYNOPSIS
    Publishes the release on GitHub, after a person has typed its version. There is no switch to skip that.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
Set-Location $root
if ([Console]::IsInputRedirected -or -not [Environment]::UserInteractive) { throw 'Only a person at a keyboard can publish a release.' }

$version = (Get-Content project.json -Raw | ConvertFrom-Json).version
$tag = "v$version"
$commit = git rev-parse HEAD
if (git status --porcelain) { throw 'There are changes that are not committed.' }
if ((Get-Content build/checked -ErrorAction Ignore) -ne $commit) { throw 'This commit has not passed ./build.ps1 check.' }
if (-not (git remote get-url origin 2>$null)) { throw 'There is no remote named origin.' }
if (git tag --list $tag) { throw "$tag exists already. Raise the version in project.json." }
git fetch --quiet origin
if ($LASTEXITCODE -ne 0) { throw 'origin cannot be reached.' }
if (-not (git branch --remotes --contains $commit)) { throw 'This commit has not been pushed.' }

./build.ps1 release
$zip = "dist/sextant-$version-windows-x64.zip"
$notes = git log --format='- %s' $(if ($last = git describe --tags --abbrev=0 2>$null) { "$last..HEAD" } else { 'HEAD' })
Write-Host "`nThis will be public:`n  $tag at $($commit.Substring(0, 10)), on $(git remote get-url origin)`n  $zip`n$(Get-Content "$zip.sha256")`n`n$($notes -join "`n")`n"
if ((Read-Host "Type $version to publish it, or anything else to stop") -cne $version) { Write-Host 'Nothing was published.'; return }

$file = New-TemporaryFile
Set-Content $file (($notes -join "`n") + "`n`nSHA-256: ``$((Get-Content "$zip.sha256").Split(' ')[0])``")
gh release create $tag $zip "$zip.sha256" --target $commit --title "Sextant $version" --notes-file $file
$code = $LASTEXITCODE
Remove-Item $file
if ($code -ne 0) { throw 'GitHub refused the release.' }
