param([Parameter(Mandatory=$true)][ValidatePattern('^[0-9]{3}$')][string]$IconId)
$ErrorActionPreference='Stop'
try{
    if([int]$IconId -lt 1 -or [int]$IconId -gt 250){throw 'Invalid icon ID.'}
    . (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
    Set-AfterdarkNativeShortcuts $PSScriptRoot $IconId
    $changed=Set-AfterdarkSpotifyShortcutIcons $PSScriptRoot $IconId
    Set-Content -LiteralPath (Join-Path $PSScriptRoot 'spotify-shortcut-count.txt') -Value $changed -Encoding ASCII
    if((Get-AfterdarkIconId $PSScriptRoot) -cne $IconId){throw 'Icon selection was not persisted.'}
    exit 0
}catch{Write-Error $_;exit 1}
