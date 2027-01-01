function Select-AfterdarkRelease {
    param([object[]]$Releases,[version]$Installed,[string]$Repo)
    $candidates = foreach ($release in $Releases) {
        if ($release.draft -or $release.tag_name -notmatch '^v\d{1,5}\.\d{1,5}\.\d{1,5}$') { continue }
        $ver = [version]($release.tag_name.Substring(1))
        if ($ver -le $Installed) { continue }
        $name = "$Repo-$ver-Setup.exe"
        $asset = @($release.assets | Where-Object { $_.name -ceq $name -and $_.state -eq 'uploaded' }) | Select-Object -First 1
        if ($asset) { [pscustomobject]@{Version=$ver; Release=$release; Asset=$asset} }
    }
    $candidates | Sort-Object Version -Descending | Select-Object -First 1
}
function Assert-AfterdarkAsset {
    param([object]$Candidate,[string]$Repo)
    $asset = $Candidate.Asset
    $expected = "https://github.com/C13ANK1LL01/$Repo/releases/download/v$($Candidate.Version)/$Repo-$($Candidate.Version)-Setup.exe"
    if ($asset.browser_download_url -cne $expected) { throw 'Unexpected release download URL.' }
    if ($asset.digest -notmatch '^sha256:[a-fA-F0-9]{64}$') { throw 'Release asset has no valid SHA-256 digest. Update refused.' }
    if ([long]$asset.size -le 0 -or [long]$asset.size -gt 104857600) { throw 'Unexpected installer size.' }
    return $expected
}
function Assert-AfterdarkFile {
    param([string]$Path,[object]$Asset)
    if ((Get-Item -LiteralPath $Path).Length -ne [long]$Asset.size) { throw 'Installer size mismatch.' }
    $actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    if ($actual -ine $Asset.digest.Substring(7)) { throw 'SHA-256 verification failed; nothing installed.' }
}
