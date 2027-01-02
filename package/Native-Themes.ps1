param([switch]$SelfTest)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$edition=Get-AfterdarkEdition $PSScriptRoot
$catalog=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if($catalog.Count -ne 250){throw 'Theme catalog is missing or incomplete.'}
$statePath=Join-Path $PSScriptRoot 'native-theme-settings.json'
$old=$null
if(Test-Path -LiteralPath $statePath){try{$old=Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json}catch{}}
$script:state=Get-AfterdarkThemeState $old $catalog
# The installed shortcut choice is authoritative, including changes made
# from the in-client icon picker rather than this Studio.
if((Test-Path -LiteralPath (Join-Path $PSScriptRoot 'shortcut-icon.txt')) -or -not $old){$script:state.icon=Get-AfterdarkIconId $PSScriptRoot}
$script:visible=@()
$script:sync=$false
$script:colorButtons=@{}
$bg=[Drawing.Color]::FromArgb(21,24,33)
$surface=[Drawing.Color]::FromArgb(34,40,54)
$muted=[Drawing.Color]::FromArgb(176,185,199)
$white=[Drawing.Color]::FromArgb(241,245,251)
$accent=[Drawing.Color]::FromArgb(132,230,199)
$form=New-Object System.Windows.Forms.Form
$form.Text=$edition.Name+' | Theme Studio'
$form.StartPosition='CenterScreen'
$form.ClientSize=[System.Drawing.Size]::new(960,803)
$form.FormBorderStyle='Sizable';$form.MaximizeBox=$true;$form.AutoScroll=$true
$form.AutoScrollMinSize=[System.Drawing.Size]::new(960,803)
$form.AutoScaleMode='Dpi';$form.Font=[System.Drawing.Font]::new('Segoe UI',[single]10)
$form.BackColor=$bg;$form.ForeColor=$white
function New-Control {
    param([string]$Type,[string]$Text,[int]$X,[int]$Y,[int]$W,[int]$H)
    $c=New-Object ("System.Windows.Forms."+$Type)
    $c.Text=$Text;$c.SetBounds($X,$Y,$W,$H);$c.ForeColor=$white;$c.BackColor=$surface
    if($Type -eq 'Label'){$c.BackColor=$bg}
    if($Type -eq 'Button'){$c.FlatStyle='Flat';$c.FlatAppearance.BorderColor=[Drawing.Color]::FromArgb(63,76,94)}
    $form.Controls.Add($c)
    return $c
}
$title=New-Control Label 'Afterdark Theme Studio' 24 14 650 36
$title.Font=[System.Drawing.Font]::new('Segoe UI Semibold',[single]21)
$subtitle=New-Control Label 'Native Spotify  |  250 themes, 250 icons and custom 4K backgrounds' 26 55 905 28
$subtitle.ForeColor=$muted
$searchLabel=New-Control Label 'Search themes' 26 93 230 22
$search=New-Control TextBox '' 26 118 250 30
$category=New-Control ComboBox '' 286 118 175 30;$category.DropDownStyle='DropDownList'
[void]$category.Items.Add('All categories');foreach($cat in @($catalog.category|Sort-Object -Unique)){[void]$category.Items.Add($cat)}
$category.SelectedIndex=0
$favOnly=New-Control CheckBox 'Favourites' 26 154 200 26
$favOnly.BackColor=$bg
$list=New-Control ListBox '' 26 185 435 483
$list.IntegralHeight=$false
$fav=New-Control Button 'Add to favourites' 26 676 200 38
$resetColors=New-Control Button 'Reset custom colours' 237 676 224 38
$themeTitle=New-Control Label '' 491 92 445 34;$themeTitle.Font=[System.Drawing.Font]::new('Segoe UI Semibold',[single]18)
$themeCat=New-Control Label '' 492 128 445 26;$themeCat.ForeColor=$muted
$preview=New-Control Panel '' 492 164 440 96
$preview.BorderStyle='FixedSingle'
$previewText=New-Object System.Windows.Forms.Label
$previewText.AutoSize=$false;$previewText.SetBounds(16,14,290,32);$previewText.Font=[System.Drawing.Font]::new('Segoe UI Semibold',[single]15)
$previewText.Text='Native Spotify preview';$preview.Controls.Add($previewText)
$previewCard=New-Object System.Windows.Forms.Panel;$previewCard.Visible=$false;$previewCard.SetBounds(16,53,318,23);$preview.Controls.Add($previewCard)
$previewAccent=New-Object System.Windows.Forms.Panel;$previewAccent.SetBounds(349,20,60,55);$preview.Controls.Add($previewAccent)
$colorNames=@('Background','Panel','Accent','Edge')
$keys=@('bg','panel','accent','edge')
for($i=0;$i -lt 4;$i++){
    $button=New-Control Button $colorNames[$i] (492+111*$i) 275 105 43
    $button.Tag=$keys[$i];$script:colorButtons[$keys[$i]]=$button
    $button.Add_Click({
        param($sender,$eventArgs)
        $palette=Get-AfterdarkNativePalette $script:state $catalog
        $dialog=New-Object System.Windows.Forms.ColorDialog
        try{
            $dialog.Color=[Drawing.ColorTranslator]::FromHtml($palette[$sender.Tag])
            $dialog.FullOpen=$true
            if($dialog.ShowDialog() -eq 'OK'){
                $script:state.custom[[string]$sender.Tag]=('#{0:X2}{1:X2}{2:X2}' -f $dialog.Color.R,$dialog.Color.G,$dialog.Color.B).ToLowerInvariant()
                Update-Preview
            }
        }finally{$dialog.Dispose()}
    })
}
$backdropLabel=New-Control Label 'Background' 492 325 440 24
$backdropPicker=New-Control ComboBox '' 492 351 194 31
$backdropPicker.DropDownStyle='DropDownList'
[void]$backdropPicker.Items.Add('Theme gradient')
[void]$backdropPicker.Items.Add('Custom wallpaper')
$chooseWall=New-Control Button 'Choose 4K image...' 695 351 148 31
$removeWall=New-Control Button 'Remove' 851 351 81 31
$wallInfo=New-Control Label '' 492 386 440 23;$wallInfo.ForeColor=$muted
$glassLabel=New-Control Label 'Glass transparency' 492 414 220 23
$glassPicker=New-Control ComboBox '' 492 438 220 31
$glassPicker.DropDownStyle='DropDownList'
$glassIds=@('clear','gaming-hub','frosted','solid')
foreach($s in @('Clear - 12% tint','Gaming Hub - 32% tint','Frosted - 58% tint','Solid - 94% tint')){[void]$glassPicker.Items.Add($s)}
$dimLabel=New-Control Label 'Wallpaper dimming' 725 414 206 23
$dimPicker=New-Control TrackBar '' 720 437 212 34
$dimPicker.Minimum=0;$dimPicker.Maximum=80;$dimPicker.SmallChange=5;$dimPicker.LargeChange=10
$dimPicker.TickFrequency=20
$script:syncBackdrop=$false
$script:wallThumb=$null
$script:previewComposite=$null
$script:wallpaperInfo=$null

$iconLabel=New-Control Label 'Windows shortcut icon' 492 478 440 24
$iconPicker=New-Control ComboBox '' 492 504 355 30;$iconPicker.DropDownStyle='DropDownList'
foreach($item in $catalog){[void]$iconPicker.Items.Add(($item.id+'  '+$item.name))}
$iconPreview=New-Control PictureBox '' 861 485 70 70;$iconPreview.SizeMode='Zoom'
$iconApply=New-Control Button 'Set shortcut icon' 492 542 355 27
$apply=New-Control Button 'Apply theme & open Spotify' 492 579 440 43
$apply.BackColor=$accent;$apply.ForeColor=$bg
$restore=New-Control Button 'Restore original Spotify' 492 632 215 38
$help=New-Control Button 'Spicetify setup help' 718 632 214 38
$import=New-Control Button 'Import theme JSON' 492 676 215 36
$export=New-Control Button 'Export theme JSON' 718 676 214 36
$performanceToggle=New-Control CheckBox 'Performance mode (no glass blur)' 492 721 440 30
$performanceToggle.BackColor=$bg;$performanceToggle.Checked=$script:state.performanceMode
$status=New-Control Label '' 26 766 905 30;$status.ForeColor=$muted
function Save-State {
    $script:state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath -Encoding UTF8
}
function Update-BackdropVisual {
    param([System.Collections.IDictionary]$Palette)
    $preview.BackgroundImage=$null
    if($script:previewComposite){$script:previewComposite.Dispose();$script:previewComposite=$null}
    $canvas=[Drawing.Bitmap]::new(440,96)
    $g=[Drawing.Graphics]::FromImage($canvas)
    try {
        $base=[Drawing.ColorTranslator]::FromHtml($Palette.bg)
        $edge=[Drawing.ColorTranslator]::FromHtml($Palette.edge)
        if($script:state.background -eq 'wallpaper' -and $script:wallThumb){
            $im=$script:wallThumb
            $scale=[Math]::Max(440.0/$im.Width,96.0/$im.Height)
            $w=[int][Math]::Round($im.Width*$scale);$h=[int][Math]::Round($im.Height*$scale)
            $g.DrawImage($im,[int][Math]::Round((440-$w)/2),[int][Math]::Round((96-$h)/2),$w,$h)
            $dim=[double]$script:state.wallpaperDim/100.0
            $shade=[Drawing.Color]::FromArgb(8,10,14)
            if((Get-AfterdarkTextColor $Palette.bg) -eq '#101010'){$shade=[Drawing.Color]::FromArgb(247,248,250);$dim=[Math]::Max($dim,0.55)}
            $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb([int]($dim*255),$shade))
            try{$g.FillRectangle($brush,0,0,440,96)}finally{$brush.Dispose()}
        }else{
            $rect=[Drawing.Rectangle]::new(0,0,440,96)
            $brush=[Drawing.Drawing2D.LinearGradientBrush]::new($rect,$base,$edge,[single]25)
            try{$g.FillRectangle($brush,$rect)}finally{$brush.Dispose()}
        }
        $glass=Get-AfterdarkGlassValues $script:state.glassMode
        $panel=[Drawing.ColorTranslator]::FromHtml($Palette.panel)
        $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb([int]($glass.Card*255),$panel))
        try{$g.FillRectangle($brush,16,53,318,23)}finally{$brush.Dispose()}
    }finally{$g.Dispose()}
    $script:previewComposite=$canvas
    $preview.BackgroundImage=$canvas;$preview.BackgroundImageLayout='Stretch'
}
function Refresh-WallpaperPreview {
    $preview.BackgroundImage=$null
    if($script:wallThumb){$script:wallThumb.Dispose();$script:wallThumb=$null}
    $script:wallpaperInfo=Get-AfterdarkWallpaperInfo $PSScriptRoot
    if($script:wallpaperInfo){
        $f=Get-AfterdarkWallpaperFile $PSScriptRoot
        $img=$null
        try{
            $img=[Drawing.Image]::FromFile($f)
            $scale=[Math]::Min(440.0/$img.Width,248.0/$img.Height)
            $w=[Math]::Max(1,[int][Math]::Round($img.Width*$scale))
            $h=[Math]::Max(1,[int][Math]::Round($img.Height*$scale))
            $script:wallThumb=[Drawing.Bitmap]::new($img,$w,$h)
        }finally{if($img){$img.Dispose()}}
    }elseif($script:state.background -eq 'wallpaper'){$script:state.background='gradient'}
}
function Sync-Backdrop {
    $script:syncBackdrop=$true
    try{
        if($script:state.background -eq 'wallpaper' -and -not $script:wallpaperInfo){$script:state.background='gradient'}
        $backdropPicker.SelectedIndex=if($script:state.background -eq 'wallpaper'){1}else{0}
        $glassPicker.SelectedIndex=[Array]::IndexOf($glassIds,[string]$script:state.glassMode)
        if($glassPicker.SelectedIndex -lt 0){$glassPicker.SelectedIndex=1}
        $dimPicker.Value=[Math]::Min(80,[Math]::Max(0,[int]$script:state.wallpaperDim))
        $dimPicker.Enabled=($script:state.background -eq 'wallpaper')
        $dimLabel.Text='Wallpaper dimming: '+$dimPicker.Value+'%'
        $wallInfo.Text=if($script:wallpaperInfo){
            'Saved local image: '+$script:wallpaperInfo.Width+' x '+$script:wallpaperInfo.Height+$(if($script:wallpaperInfo.Width -eq 3840 -and $script:wallpaperInfo.Height -eq 2160){' (4K UHD)'}else{''})
        }else{'Choose JPG or PNG, up to 4K output. No image uploaded.'}
        $removeWall.Enabled=($null -ne $script:wallpaperInfo)
    }finally{$script:syncBackdrop=$false}
    Update-Preview
}
function Select-LocalWallpaper {
    $dialog=New-Object System.Windows.Forms.OpenFileDialog
    try{
        $dialog.Title='Choose your local 4K wallpaper'
        $dialog.Filter='Wallpaper images (*.jpg;*.jpeg;*.png)|*.jpg;*.jpeg;*.png'
        if($dialog.ShowDialog() -eq 'OK'){
            $form.UseWaitCursor=$true;$status.Text='Preparing wallpaper locally...';$form.Refresh()
            [void](Import-AfterdarkWallpaper $dialog.FileName $PSScriptRoot)
            $script:state.background='wallpaper'
            Refresh-WallpaperPreview;Sync-Backdrop;Save-State
            $status.Text='Wallpaper ready. Apply theme to use it in Spotify.'
        }
    }catch{Show-Error $_.Exception.Message;$status.Text='Wallpaper not changed.'}
    finally{$form.UseWaitCursor=$false;$dialog.Dispose()}
}

function Update-Preview {
    $t=$catalog|Where-Object{$_.id -ceq $script:state.theme}|Select-Object -First 1
    $p=Get-AfterdarkNativePalette $script:state $catalog
    $themeTitle.Text=$t.name;$themeCat.Text=$t.category
    $preview.BackColor=[Drawing.ColorTranslator]::FromHtml($p.bg)
    $previewText.BackColor=[Drawing.Color]::Transparent;$previewText.ForeColor=[Drawing.ColorTranslator]::FromHtml((Get-AfterdarkTextColor $p.bg))
    Update-BackdropVisual $p
    $previewAccent.BackColor=[Drawing.ColorTranslator]::FromHtml($p.accent)
    foreach($k in $keys){$b=$script:colorButtons[$k];$b.BackColor=[Drawing.ColorTranslator]::FromHtml($p[$k]);$b.ForeColor=[Drawing.ColorTranslator]::FromHtml((Get-AfterdarkTextColor $p[$k]))}
    $fav.Text=if($script:state.favorites.theme -contains $t.id){'Remove from favourites'}else{'Add to favourites'}
}
function Refresh-Themes {
    $script:sync=$true
    try{
        $query=$search.Text.Trim()
        $script:visible=@($catalog|Where-Object{
            ($category.SelectedIndex -eq 0 -or $_.category -eq [string]$category.SelectedItem) -and
            (-not $favOnly.Checked -or $script:state.favorites.theme -contains $_.id) -and
            (-not $query -or $_.name.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0)
        })
        $list.BeginUpdate();$list.Items.Clear();$selected=-1
        for($i=0;$i -lt $script:visible.Count;$i++){
            $item=$script:visible[$i]
            [void]$list.Items.Add(($item.name+'  |  '+$item.category))
            if($item.id -ceq $script:state.theme){$selected=$i}
        }
        $list.SelectedIndex=$selected
        $list.EndUpdate()
        Update-Preview
    }finally{$script:sync=$false}
}
$script:afterdarkWindowIcon=$null
function Update-Icon {
    $icoPath=Join-Path $PSScriptRoot ("extension\icons\scene-logo-v3\"+$script:state.icon+'.ico')
    if(Test-Path -LiteralPath $icoPath -PathType Leaf){
        $newIcon=[Drawing.Icon]::new($icoPath)
        $previous=$script:afterdarkWindowIcon
        $form.Icon=$newIcon
        $script:afterdarkWindowIcon=$newIcon
        if($previous){$previous.Dispose()}
    }
    if($iconPreview.Image){$iconPreview.Image.Dispose();$iconPreview.Image=$null}
    $file=Join-Path $PSScriptRoot ("extension\icons\"+$script:state.icon+'.png')
    if(Test-Path -LiteralPath $file){
        $stream=[IO.MemoryStream]::new([IO.File]::ReadAllBytes($file))
        try{$img=[Drawing.Image]::FromStream($stream);try{$iconPreview.Image=[Drawing.Bitmap]::new($img)}finally{$img.Dispose()}}finally{$stream.Dispose()}
    }
}
function Sync-Icon {
    for($i=0;$i -lt $catalog.Count;$i++){if($catalog[$i].id -ceq $script:state.icon){$iconPicker.SelectedIndex=$i;break}}
    Update-Icon
}
function Show-Error([string]$Message){[void][System.Windows.Forms.MessageBox]::Show($Message,$edition.Name,'OK','Warning')}
$list.Add_SelectedIndexChanged({
    if(-not $script:sync -and $list.SelectedIndex -ge 0){
        $script:state.theme=$script:visible[$list.SelectedIndex].id
        $script:state.custom=[ordered]@{}
        Update-Preview
    }
})
$backdropPicker.Add_SelectedIndexChanged({
    if($script:syncBackdrop){return}
    if($backdropPicker.SelectedIndex -eq 1){
        if(-not $script:wallpaperInfo){Select-LocalWallpaper;if(-not $script:wallpaperInfo){$script:state.background='gradient'}}
        else{$script:state.background='wallpaper'}
    }else{$script:state.background='gradient'}
    Sync-Backdrop
})
$chooseWall.Add_Click({Select-LocalWallpaper})
$removeWall.Add_Click({
    if([System.Windows.Forms.MessageBox]::Show('Remove the Afterdark local wallpaper copy? Your original image is not changed. Apply or restore the theme to update Spotify as well.',$edition.Name,'YesNo','Question') -ne 'Yes'){return}
    try{
        $f=Get-AfterdarkWallpaperFile $PSScriptRoot
        if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}
        $script:state.background='gradient';Refresh-WallpaperPreview;Sync-Backdrop;Save-State
        $status.Text='Local wallpaper removed. Apply to refresh Spotify.'
    }catch{Show-Error $_.Exception.Message}
})
$glassPicker.Add_SelectedIndexChanged({
    if(-not $script:syncBackdrop -and $glassPicker.SelectedIndex -ge 0){
        $script:state.glassMode=$glassIds[$glassPicker.SelectedIndex];Update-Preview
    }
})
$dimPicker.Add_ValueChanged({
    if(-not $script:syncBackdrop){
        $script:state.wallpaperDim=$dimPicker.Value;$dimLabel.Text='Wallpaper dimming: '+$dimPicker.Value+'%';Update-Preview
    }
})

$search.Add_TextChanged({Refresh-Themes});$category.Add_SelectedIndexChanged({Refresh-Themes});$favOnly.Add_CheckedChanged({Refresh-Themes})
$fav.Add_Click({
    $id=$script:state.theme
    if($script:state.favorites.theme -contains $id){$script:state.favorites.theme=@($script:state.favorites.theme|Where-Object{$_ -cne $id})}
    else{$script:state.favorites.theme=@($script:state.favorites.theme)+@($id)}
    Save-State;Refresh-Themes
})
$resetColors.Add_Click({$script:state.custom=[ordered]@{};Update-Preview})
$iconPicker.Add_SelectedIndexChanged({if($iconPicker.SelectedIndex -ge 0){$script:state.icon=$catalog[$iconPicker.SelectedIndex].id;Update-Icon}})
$iconApply.Add_Click({
    try{Set-AfterdarkNativeShortcuts $PSScriptRoot $script:state.icon;[void](Set-AfterdarkSpotifyShortcutIcons $PSScriptRoot $script:state.icon);Save-State;$status.Text='Spotify and Afterdark shortcut icons updated.'}catch{Show-Error $_.Exception.Message}
})
$performanceToggle.Add_CheckedChanged({$script:state.performanceMode=$performanceToggle.Checked;Update-Preview})
$help.Add_Click({Start-Process 'https://spicetify.app/docs/getting-started'})
$apply.Add_Click({
    try{
        if(-not (Request-AfterdarkDependencies $PSScriptRoot -AlwaysConfirm)){return}
        if(-not (Test-Path -LiteralPath (Join-Path $env:APPDATA 'Spotify\prefs') -PathType Leaf)){
            Open-AfterdarkSpotify
            Show-Error 'Spotify is installed. Sign in normally and wait about a minute before applying a theme.'
            return
        }
        $form.UseWaitCursor=$true;$apply.Enabled=$false;$status.Text='Applying cosmetic theme...';$form.Refresh()
        Save-State
        [void](Set-AfterdarkSpotifyTheme $PSScriptRoot $script:state $catalog)
        Open-AfterdarkSpotify
        Save-State;$status.Text='Theme applied. Spotify has opened.';$form.Close()
    }catch{$status.Text='Theme not applied.';Show-Error $_.Exception.Message}
    finally{$apply.Enabled=$true;$form.UseWaitCursor=$false}
})
$restore.Add_Click({
    try{
        $cli=Find-AfterdarkSpicetify
        if(-not $cli){throw 'Spicetify is not installed.'}
        if([System.Windows.Forms.MessageBox]::Show('Restore Spotify to its original appearance? This removes currently applied Spicetify modifications, including other themes/extensions, but keeps their configuration files. Your account and library are not affected.',$edition.Name,'YesNo','Question') -ne 'Yes'){return}
        [void](Invoke-AfterdarkSpicetify $cli @('restore'))
        $receipt=Get-AfterdarkThemeReceiptPath $PSScriptRoot
        if(Test-Path -LiteralPath $receipt){Remove-Item -LiteralPath $receipt -Force}
        $consentPath=Get-AfterdarkProvisionConsentPath $PSScriptRoot
        if(Test-Path -LiteralPath $consentPath){Remove-Item -LiteralPath $consentPath -Force}
        $status.Text='Original Spotify restored. Reopen Spotify if needed.'
    }catch{Show-Error $_.Exception.Message}
})
$import.Add_Click({
    $dialog=New-Object System.Windows.Forms.OpenFileDialog
    try{
        $dialog.Filter='Afterdark theme settings (*.json)|*.json'
        if($dialog.ShowDialog() -eq 'OK'){
            if((Get-Item -LiteralPath $dialog.FileName).Length -gt 1048576){throw 'Theme JSON exceeds 1 MiB.'}
            $loaded=Get-Content -LiteralPath $dialog.FileName -Raw -Encoding UTF8|ConvertFrom-Json
            $script:state=Get-AfterdarkThemeState $loaded $catalog
            $performanceToggle.Checked=$script:state.performanceMode;Refresh-Themes;Sync-Icon;Sync-Backdrop;Save-State;$status.Text='Theme settings imported. Wallpaper file stays local.'
        }
    }catch{Show-Error $_.Exception.Message}finally{$dialog.Dispose()}
})
$export.Add_Click({
    $dialog=New-Object System.Windows.Forms.SaveFileDialog
    try{
        $dialog.Filter='Afterdark theme settings (*.json)|*.json';$dialog.FileName='afterdark-theme.json'
        if($dialog.ShowDialog() -eq 'OK'){$script:state|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $dialog.FileName -Encoding UTF8;$status.Text='Theme settings exported.'}
    }catch{Show-Error $_.Exception.Message}finally{$dialog.Dispose()}
})
Refresh-WallpaperPreview;Refresh-Themes;Sync-Icon;Sync-Backdrop
$status.Text=if(Find-AfterdarkSpicetify){'Spicetify available. Choose a palette and apply.'}else{'Click Apply to set up official Spotify and theme support automatically.'}
try{
    if($SelfTest){if($list.Items.Count -ne 250 -or $iconPicker.Items.Count -ne 250 -or $glassPicker.Items.Count -ne 4 -or $backdropPicker.Items.Count -ne 2){throw 'Studio catalog or glass controls failed.'};Write-Host 'Native studio UI loaded 250 themes and icons.'}
    else{[void]$form.ShowDialog();Save-State}
}finally{if($iconPreview.Image){$iconPreview.Image.Dispose()};$preview.BackgroundImage=$null;if($script:wallThumb){$script:wallThumb.Dispose()};if($script:previewComposite){$script:previewComposite.Dispose()};$form.Dispose();if($script:afterdarkWindowIcon){$script:afterdarkWindowIcon.Dispose()}}

