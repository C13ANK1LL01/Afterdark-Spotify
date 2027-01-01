param([switch]$SelfTest)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$edition=Get-AfterdarkEdition $PSScriptRoot
$catalog=@(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw -Encoding UTF8 | ConvertFrom-Json)
if($catalog.Count -ne 250){throw 'Theme catalog is missing or incomplete.'}
$statePath=Join-Path $PSScriptRoot 'native-theme-settings.json'
$old=$null
if(Test-Path -LiteralPath $statePath){try{$old=Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json}catch{}}
$script:state=Get-AfterdarkThemeState $old $catalog
if(-not $old){$script:state.icon=Get-AfterdarkIconId $PSScriptRoot}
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
$form.ClientSize=[System.Drawing.Size]::new(960,640)
$form.FormBorderStyle='FixedDialog';$form.MaximizeBox=$false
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
$subtitle=New-Control Label 'Native Spotify  |  250 themes and 250 icons' 26 55 905 28
$subtitle.ForeColor=$muted
$searchLabel=New-Control Label 'Search themes' 26 93 230 22
$search=New-Control TextBox '' 26 118 250 30
$category=New-Control ComboBox '' 286 118 175 30;$category.DropDownStyle='DropDownList'
[void]$category.Items.Add('All categories');foreach($cat in @($catalog.category|Sort-Object -Unique)){[void]$category.Items.Add($cat)}
$category.SelectedIndex=0
$favOnly=New-Control CheckBox 'Favourites' 26 154 200 26
$favOnly.BackColor=$bg
$list=New-Control ListBox '' 26 185 435 358
$list.IntegralHeight=$false
$fav=New-Control Button 'Add to favourites' 26 554 200 38
$resetColors=New-Control Button 'Reset custom colours' 237 554 224 38
$themeTitle=New-Control Label '' 491 92 445 34;$themeTitle.Font=[System.Drawing.Font]::new('Segoe UI Semibold',[single]18)
$themeCat=New-Control Label '' 492 128 445 26;$themeCat.ForeColor=$muted
$preview=New-Control Panel '' 492 164 440 96
$preview.BorderStyle='FixedSingle'
$previewText=New-Object System.Windows.Forms.Label
$previewText.AutoSize=$false;$previewText.SetBounds(16,14,290,32);$previewText.Font=[System.Drawing.Font]::new('Segoe UI Semibold',[single]15)
$previewText.Text='Native Spotify preview';$preview.Controls.Add($previewText)
$previewCard=New-Object System.Windows.Forms.Panel;$previewCard.SetBounds(16,53,318,23);$preview.Controls.Add($previewCard)
$previewAccent=New-Object System.Windows.Forms.Panel;$previewAccent.SetBounds(349,20,60,55);$preview.Controls.Add($previewAccent)
$colorNames=@('Background','Panel','Accent','Edge')
$keys=@('bg','panel','accent','edge')
for($i=0;$i -lt 4;$i++){
    $button=New-Control Button $colorNames[$i] (492+111*$i) 275 105 51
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
$iconLabel=New-Control Label 'Windows shortcut icon' 492 340 440 24
$iconPicker=New-Control ComboBox '' 492 366 355 30;$iconPicker.DropDownStyle='DropDownList'
foreach($item in $catalog){[void]$iconPicker.Items.Add(($item.id+'  '+$item.name))}
$iconPreview=New-Control PictureBox '' 861 349 70 70;$iconPreview.SizeMode='Zoom'
$iconApply=New-Control Button 'Set shortcut icon' 492 409 355 33
$apply=New-Control Button 'Apply theme & open Spotify' 492 461 440 43
$apply.BackColor=$accent;$apply.ForeColor=$bg
$restore=New-Control Button 'Restore original Spotify' 492 514 215 38
$help=New-Control Button 'Spicetify setup help' 718 514 214 38
$import=New-Control Button 'Import theme JSON' 492 561 215 34
$export=New-Control Button 'Export theme JSON' 718 561 214 34
$status=New-Control Label '' 26 607 905 25;$status.ForeColor=$muted
function Save-State {
    $script:state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath -Encoding UTF8
}
function Update-Preview {
    $t=$catalog|Where-Object{$_.id -ceq $script:state.theme}|Select-Object -First 1
    $p=Get-AfterdarkNativePalette $script:state $catalog
    $themeTitle.Text=$t.name;$themeCat.Text=$t.category
    $preview.BackColor=[Drawing.ColorTranslator]::FromHtml($p.bg)
    $previewText.BackColor=$preview.BackColor;$previewText.ForeColor=[Drawing.ColorTranslator]::FromHtml((Get-AfterdarkTextColor $p.bg))
    $previewCard.BackColor=[Drawing.ColorTranslator]::FromHtml($p.panel);$previewAccent.BackColor=[Drawing.ColorTranslator]::FromHtml($p.accent)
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
function Update-Icon {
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
    try{Set-AfterdarkNativeShortcuts $PSScriptRoot $script:state.icon;Save-State;$status.Text='Shortcut icon updated.'}catch{Show-Error $_.Exception.Message}
})
$help.Add_Click({Start-Process 'https://spicetify.app/docs/getting-started'})
$apply.Add_Click({
    try{
        if(-not (Find-AfterdarkSpicetify)){
            if([System.Windows.Forms.MessageBox]::Show('Native themes require the optional Spicetify CLI. Open its official setup instructions? Spotify itself still works without it.',$edition.Name,'YesNo','Information') -eq 'Yes'){Start-Process 'https://spicetify.app/docs/getting-started'}
            return
        }
        $warning='Spicetify is an unofficial visual customisation tool. Applying may restart Spotify. Both Afterdark editions share the installed Spotify client, so this theme will also appear in the other edition. No audio settings, downloads or accounts are changed. Apply now?'
        if([System.Windows.Forms.MessageBox]::Show($warning,$edition.Name,'YesNo','Question') -ne 'Yes'){return}
        $form.UseWaitCursor=$true;$apply.Enabled=$false;$status.Text='Applying cosmetic theme...';$form.Refresh()
        [void](Set-AfterdarkSpotifyTheme $PSScriptRoot $script:state $catalog)
        Save-State;$status.Text='Theme applied. Spotify has opened.'
    }catch{$status.Text='Theme not applied.';Show-Error $_.Exception.Message}
    finally{$apply.Enabled=$true;$form.UseWaitCursor=$false}
})
$restore.Add_Click({
    try{
        $cli=Find-AfterdarkSpicetify
        if(-not $cli){throw 'Spicetify is not installed.'}
        if([System.Windows.Forms.MessageBox]::Show('Restore Spotify to its original appearance? This removes currently applied Spicetify modifications, including other themes/extensions, but keeps their configuration files. Your account and library are not affected.',$edition.Name,'YesNo','Question') -ne 'Yes'){return}
        [void](Invoke-AfterdarkSpicetify $cli @('restore'))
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
            Refresh-Themes;Sync-Icon;Save-State;$status.Text='Theme settings imported.'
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
Refresh-Themes;Sync-Icon
$status.Text=if(Find-AfterdarkSpicetify){'Spicetify available. Choose a palette and apply.'}else{'Optional Spicetify setup required for native themes. Spotify can already play normally.'}
try{
    if($SelfTest){if($list.Items.Count -ne 250 -or $iconPicker.Items.Count -ne 250){throw 'Studio catalog failed.'};Write-Host 'Native studio UI loaded 250 themes and icons.'}
    else{[void]$form.ShowDialog();Save-State}
}finally{if($iconPreview.Image){$iconPreview.Image.Dispose()};$form.Dispose()}
