param([Parameter(Mandatory=$true)][ValidatePattern('\A(?:[0-9]{3}|ico[a-f0-9]{64})\z')][string]$IconId)
$ErrorActionPreference='Stop'
try{
    if($IconId -cnotmatch '\Aico[a-f0-9]{64}\z' -and ([int]$IconId -lt 1 -or [int]$IconId -gt 250)){throw 'Invalid icon ID.'}
    . (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
    Set-AfterdarkNativeShortcuts $PSScriptRoot $IconId
    $changed=Set-AfterdarkSpotifyShortcutIcons $PSScriptRoot $IconId
    Set-Content -LiteralPath (Join-Path $PSScriptRoot 'spotify-shortcut-count.txt') -Value $changed -Encoding ASCII
    if((Get-AfterdarkIconId $PSScriptRoot) -cne $IconId){throw 'Icon selection was not persisted.'}
    exit 0
}catch{Write-Error $_;exit 1}
