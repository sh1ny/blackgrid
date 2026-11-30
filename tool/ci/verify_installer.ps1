$ErrorActionPreference = 'Stop'

if (-not $IsWindows -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    -not $env:RUNNER_TEMP) {
    throw 'The installer probe runs only on a GitHub-hosted Windows runner.'
}

$release = Join-Path $PSScriptRoot '../../build/release'
$setup = @(Get-ChildItem -LiteralPath $release -Filter 'Targrid-*-windows-x64-setup.exe' -File)
if ($setup.Count -ne 1) {
    throw "Expected one packaged Targrid installer in $release; found $($setup.Count)."
}

$local = [Environment]::GetFolderPath('LocalApplicationData')
$programs = [Environment]::GetFolderPath('Programs')
$registry = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
$oldKey = Join-Path $registry '{3DBFACF4-DBDB-4BC3-A5CA-2EC50C0BB82E}_is1'
$newKey = Join-Path $registry '{364E4006-9FA2-44A3-81FC-D7ADCF833EF2}_is1'
$oldProfile = Join-Path $local 'Blackgrid'
$newProfile = Join-Path $local 'Targrid'
$destination = Join-Path $local 'Targrid-backup'
$oldLink = Join-Path $programs 'Blackgrid.lnk'
$newLink = Join-Path $programs 'Targrid.lnk'
foreach ($path in $oldKey, $newKey, $oldProfile, $newProfile, $destination, $oldLink, $newLink) {
    if (Test-Path -LiteralPath $path) { throw "Refusing to touch pre-existing state: $path" }
}

$scratch = (New-Item -ItemType Directory -Path (Join-Path $env:RUNNER_TEMP "targrid-installer-$([Guid]::NewGuid())")).FullName
$oldProgram = (New-Item -ItemType Directory -Path (Join-Path $scratch 'old install')).FullName
$oldExe = Join-Path $oldProgram 'blackgrid.exe'
$oldDll = Join-Path $oldProgram 'flutter_windows.dll'
$oldData = Join-Path $oldProfile 'blackgrid.sqlite'
$newData = Join-Path $newProfile 'targrid.sqlite'

function Invoke-PackageProcess($name, $file, [string[]] $options, $expected, $reason) {
    $log = Join-Path $scratch "$name.log"
    $arguments = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$log`"") + $options
    $process = Start-Process -FilePath $file -WorkingDirectory $scratch -ArgumentList $arguments -Wait -PassThru
    if ($process.ExitCode -ne $expected -or
        ($reason -and -not (Select-String -LiteralPath $log -SimpleMatch $reason -Quiet))) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log | Write-Host }
        throw "$name exited $($process.ExitCode); expected $expected and log reason '$reason'."
    }
    Write-Host "$name passed"
}

function Install-Targrid($name, $target, $expected = 0, $reason = '') {
    Invoke-PackageProcess $name $setup[0].FullName @("/DIR=`"$target`"", '/MERGETASKS=!desktopicon') $expected $reason
}

function Assert-Absent($path) {
    if (Test-Path -LiteralPath $path) { throw "Unexpected path after installer operation: $path" }
}

function Assert-Unchanged($hashes) {
    foreach ($path in $hashes.Keys) {
        if ((Get-FileHash -LiteralPath $path).Hash -cne $hashes[$path]) {
            throw "Installer changed a file it does not own: $path"
        }
    }
}

New-Item -ItemType Directory -Path $oldProfile, $newProfile | Out-Null
Set-Content -LiteralPath $oldExe -Value 'Blackgrid executable fixture'
Set-Content -LiteralPath $oldDll -Value 'Blackgrid shared dependency fixture'
Set-Content -LiteralPath $oldData -Value 'Blackgrid profile fixture'
Set-Content -LiteralPath $newData -Value 'Targrid profile fixture'
New-Item -Path $oldKey -Force | Out-Null
New-ItemProperty -LiteralPath $oldKey -Name DisplayName -Value Blackgrid | Out-Null
New-ItemProperty -LiteralPath $oldKey -Name InstallLocation -Value $oldProgram | Out-Null
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($oldLink)
$shortcut.TargetPath = $oldExe
$shortcut.Save()
$hashes = @{}
foreach ($path in $oldExe, $oldDll, $oldData, $newData, $oldLink) {
    $hashes[$path] = (Get-FileHash -LiteralPath $path).Hash
}

Install-Targrid 'old install refused' $oldProgram 7 'This folder contains Blackgrid. Choose a different folder for Targrid.'
Assert-Absent (Join-Path $oldProgram 'targrid.exe')
if (@(Get-ChildItem -LiteralPath $oldProgram -Force).Count -ne 2) {
    throw "Setup wrote into the refused directory: $oldProgram"
}
foreach ($profile in $oldProfile, $newProfile) {
    $child = Join-Path $profile 'must not be created'
    Install-Targrid "$(Split-Path -Leaf $profile) profile refused" $profile 7 'Choose a program folder outside the Blackgrid and Targrid data folders.'
    Install-Targrid "$(Split-Path -Leaf $profile) profile child refused" $child 7 'Choose a program folder outside the Blackgrid and Targrid data folders.'
    Assert-Absent $child
    if (@(Get-ChildItem -LiteralPath $profile -Force).Count -ne 1) {
        throw "Setup wrote into the refused profile: $profile"
    }
}
Assert-Absent $newKey
Assert-Absent $newLink
Assert-Unchanged $hashes

Install-Targrid 'separate install' $destination
$exe = Join-Path $destination 'targrid.exe'
$properties = (Get-Item -LiteralPath $exe).VersionInfo
foreach ($field in @{ FileDescription = 'Targrid'; ProductName = 'Targrid'; InternalName = 'targrid'; OriginalFilename = 'targrid.exe' }.GetEnumerator()) {
    $actual = $properties.($field.Key)
    if ($actual -cne $field.Value) { throw "$($field.Key) was '$actual', expected '$($field.Value)'." }
}
if ((Get-ItemPropertyValue -LiteralPath $newKey -Name DisplayName) -cne 'Targrid' -or
    (Get-ItemPropertyValue -LiteralPath $oldKey -Name DisplayName) -cne 'Blackgrid' -or
    $shell.CreateShortcut($newLink).TargetPath -ine $exe) {
    throw 'Targrid did not install under its own name, shortcut and uninstall identity.'
}
Assert-Unchanged $hashes

$notice = Join-Path $destination 'THIRD_PARTY_NOTICES.md'
$noticeHash = (Get-FileHash -LiteralPath $notice).Hash
Set-Content -LiteralPath $notice -Value 'Changed install fixture'
Install-Targrid 'reinstall' $destination
if ((Get-FileHash -LiteralPath $notice).Hash -cne $noticeHash) {
    throw 'Reinstall did not replace the changed bundled file.'
}

$uninstaller = Join-Path $destination 'unins000.exe'
Invoke-PackageProcess 'uninstall' $uninstaller @() 0 ''
Assert-Absent $destination
Assert-Absent $newLink
Assert-Absent $newKey
Assert-Unchanged $hashes
if ((Get-ItemPropertyValue -LiteralPath $oldKey -Name DisplayName) -cne 'Blackgrid' -or
    (Get-ItemPropertyValue -LiteralPath $oldKey -Name InstallLocation) -ine $oldProgram) {
    throw 'The previous Blackgrid registration changed.'
}
Write-Host 'Installer refused protected destinations, installed and reinstalled separately, and uninstalled without changing either profile.'
