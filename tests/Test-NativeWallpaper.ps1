$ErrorActionPreference='Stop'
. "$PSScriptRoot/../package/NativeThemeCore.ps1"
Add-Type -AssemblyName System.Drawing
$root=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkWallpaperTest-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
try{
    $source=Join-Path $root 'source 4K.png'
    $img=[Drawing.Bitmap]::new(3840,2160,[Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g=[Drawing.Graphics]::FromImage($img)
    try{$g.Clear([Drawing.Color]::FromArgb(34,84,145));$img.Save($source,[Drawing.Imaging.ImageFormat]::Png)}
    finally{$g.Dispose();$img.Dispose()}
    $before=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    $info=Import-AfterdarkWallpaper $source $root
    if($info.Width -ne 3840 -or $info.Height -ne 2160){throw "4K image dimensions not preserved: $($info.Width) x $($info.Height)"}
    $actual=Get-AfterdarkWallpaperInfo $root
    if(-not $actual -or $actual.Width -ne 3840 -or $actual.Height -ne 2160){throw 'Normalised image missing'}
    if((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $before){throw 'Original image changed'}
    $small=Join-Path $root 'smaller.png'
    $img=[Drawing.Bitmap]::new(640,360)
    try{$img.Save($small,[Drawing.Imaging.ImageFormat]::Png)}finally{$img.Dispose()}
    $info=Import-AfterdarkWallpaper $small $root
    if($info.Width -ne 640 -or $info.Height -ne 360){throw 'Smaller image was upscaled'}
    $bad=Join-Path $root 'bad.png';Set-Content -LiteralPath $bad -Value 'invalid image'
    $rejected=$false
    try{[void](Import-AfterdarkWallpaper $bad $root)}catch{$rejected=$true}
    if(-not $rejected -or (Get-AfterdarkWallpaperInfo $root).Width -ne 640){throw 'Malformed image handling failed'}
    Write-Host '4K image, smaller image, replacement, original file integrity and invalid file rejection passed.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue}
