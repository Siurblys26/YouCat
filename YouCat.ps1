Add-Type -AssemblyName System.Windows.Forms,System.Drawing
if (!('YouCatShellIdentity' -as [type])) {
    Add-Type -TypeDefinition @"
using System.Runtime.InteropServices;
public static class YouCatShellIdentity {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern int SetCurrentProcessExplicitAppUserModelID(string appId);
}
"@
}
[void][YouCatShellIdentity]::SetCurrentProcessExplicitAppUserModelID('Siurblys26.YouCat')
[Windows.Forms.Application]::EnableVisualStyles()
$settingsFile = Join-Path $PSScriptRoot 'settings.json'
$legacySettings = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'MYT\settings.json'
$settingsToRead = if (Test-Path -LiteralPath $settingsFile -PathType Leaf) { $settingsFile } else { $legacySettings }
$savedSettings = $null
$settingsReadFailed = $false
if (Test-Path -LiteralPath $settingsToRead -PathType Leaf) {
    try { $savedSettings = Get-Content -LiteralPath $settingsToRead -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop }
    catch { $settingsReadFailed = $true }
}
$uiLanguage = if ($savedSettings.Language -eq 'lt') { 'lt' } else { 'en' }
function Get-UiText([string]$lithuanian,[string]$english) {
    if ($uiLanguage -eq 'en') { return $english }
    return $lithuanian
}
$form = New-Object Windows.Forms.Form
$appVersion = 'v0.1'
$form.Text = "YouCat $appVersion | $(Get-UiText 'Vaizdo atsisiuntimas' 'Video downloader')"
$appIconPath = Join-Path $PSScriptRoot 'YouCat.ico'
$appIcon = $null
if ([IO.File]::Exists($appIconPath)) {
    $appIcon = [Drawing.Icon]::new($appIconPath)
    $form.Icon = $appIcon
}
$form.ClientSize = [Drawing.Size]::new(940,577)
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.StartPosition = 'CenterScreen'
$form.Font = [Drawing.Font]::new('Segoe UI',10)
$form.BackColor = [Drawing.Color]::FromArgb(247,249,252)
$form.ForeColor = [Drawing.Color]::FromArgb(29,43,65)
function Add-Control($type,$caption,$x,$y,$width,$height) {
    $control = New-Object "Windows.Forms.$type"
    $control.Text = $caption
    $control.SetBounds($x,$y,$width,$height)
    $form.Controls.Add($control)
    $control
}
$null = Add-Control Label (Get-UiText 'Vaizdo arba garso nuoroda' 'Video or audio URL') 20 18 670 24
$language = Add-Control ComboBox '' 804 12 116 27
$language.AccessibleName = Get-UiText 'Programos kalba' 'App language'
$language.DropDownStyle = 'DropDownList'
[void]$language.Items.AddRange(@('Lietuvių','English'))
$language.SelectedIndex = if ($uiLanguage -eq 'en') { 1 } else { 0 }
$urlFrame = Add-Control Panel '' 20 43 730 33
$urlFrame.BorderStyle = 'FixedSingle'
$urlFrame.BackColor = [Drawing.SystemColors]::Window
$url = New-Object Windows.Forms.TextBox
$url.BorderStyle = 'None'
$url.SetBounds(8,7,712,23)
$url.AccessibleName = (Get-UiText 'Vaizdo arba garso nuoroda' 'Video or audio URL')
$urlFrame.Controls.Add($url)
$urlFrame.Add_Click({ if ($url.Enabled) { [void]$url.Focus() } })
$scan = Add-Control Button (Get-UiText 'Rasti formatus' 'Find formats') 763 43 157 33
$cookies = Add-Control CheckBox (Get-UiText 'Firefox prisijungimas (YouTube Premium)' 'Firefox sign-in (YouTube Premium)') 20 81 385 30
$preferAv2 = Add-Control CheckBox (Get-UiText 'Rinktis AV2, jei yra' 'Prefer AV2') 420 81 155 30
$playlist = Add-Control CheckBox (Get-UiText 'Visas grojaraštis' 'Entire playlist') 582 81 138 30
$originalAudio = Add-Control CheckBox (Get-UiText 'Auto: tik originalus garsas' 'Auto: original audio only') 723 81 197 30
$hint = Add-Control Label (Get-UiText 'Viešą 4K įrašą galima atsisiųsti be naršyklės ir prisijungimo, jei yra 4K formatas.' 'Public 4K videos can be downloaded without signing in if a 4K format is available.') 20 111 700 22
$hint.ForeColor = [Drawing.Color]::DimGray
$formatLabel = Add-Control Label (Get-UiText 'Formatas' 'Format') 616 155 96 21
$resolutionLabel = Add-Control Label (Get-UiText 'Raiška' 'Resolution') 720 155 96 21
$videoLabel = Add-Control Label (Get-UiText 'Vaizdo takelis' 'Video track') 20 135 584 21
$formatFilter = Add-Control ComboBox '' 616 177 96 28
$resolutionFilter = Add-Control ComboBox '' 720 177 96 28
$codecLabel = Add-Control Label (Get-UiText 'Kodekas' 'Codec') 824 155 96 21
$codecFilter = Add-Control ComboBox '' 824 177 96 28
$video = Add-Control ComboBox '' 20 177 584 28
$video.DropDownWidth = 615
$videoColumnPattern = '{0,-8} {1,12}  {2,-10} {3,-5} {4,-6} {5,10}  {6}'
$videoColumns = Add-Control Label '' 23 156 581 20
$videoColumns.Text = $videoColumnPattern -f 'ID',(Get-UiText 'Dydis' 'Size'),(Get-UiText 'Matmenys' 'Dimensions'),(Get-UiText 'Tipas' 'Type'),(Get-UiText 'Kod.' 'Codec'),(Get-UiText 'Srautas' 'Bitrate'),(Get-UiText 'Kokybė' 'Quality')
$videoColumns.ForeColor = [Drawing.Color]::FromArgb(77,98,128)
$fromLabel = Add-Control Label (Get-UiText 'Nuo įrašo' 'From item') 616 155 96 21
$toLabel = Add-Control Label (Get-UiText 'Iki (0 – visi)' 'To (0 = all)') 720 155 96 21
$fromItem = Add-Control NumericUpDown '' 616 177 96 28
$toItem = Add-Control NumericUpDown '' 720 177 96 28
$fromItem.Maximum = $toItem.Maximum = [int]::MaxValue
$fromItem.Minimum = 1
$fromItem.Value = 1
$toItem.Value = 0
function Update-PlaylistControls {
    foreach ($control in @($formatLabel,$resolutionLabel,$codecLabel,$formatFilter,$resolutionFilter,$codecFilter)) { $control.Visible = !$playlist.Checked }
    foreach ($control in @($fromLabel,$toLabel,$fromItem,$toItem)) { $control.Visible = $playlist.Checked }
    $videoColumns.Visible = !$playlist.Checked
    $videoLabel.Text = if ($playlist.Checked) { (Get-UiText 'Vaizdo kokybė' 'Video quality') } else { (Get-UiText 'Vaizdo takelis' 'Video track') }
}
$playlist.Add_CheckedChanged({ Update-PlaylistControls })
Update-PlaylistControls
foreach ($filter in @($formatFilter,$resolutionFilter,$codecFilter)) {
    $filter.DropDownStyle = 'DropDownList'
    [void]$filter.Items.Add((Get-UiText 'Visi' 'All'))
    $filter.SelectedIndex = 0
    $filter.Enabled = $false
}
$null = Add-Control Label (Get-UiText 'Garso takelis' 'Audio track') 20 207 700 21
$audio = Add-Control ComboBox '' 20 229 900 28
$listFont = [Drawing.Font]::new('Consolas',9)
$videoColumns.Font = $listFont
function Get-TrackGroupGap($sender,[int]$index) {
    if ($playlist.Checked -or $index -le 0 -or $index -ge $sender.Items.Count) { return 0 }
    $item = $sender.Items[$index]
    $previous = $sender.Items[$index - 1]
    $different = if ($sender -eq $audio) {
        $item.Id -and $item.Id -ne 'none' -and ($previous.Id -eq 'none' -or $item.Language -ne $previous.Language)
    } else {
        !$item.Id -or $item.Height -ne $previous.Height -or $item.Width -ne $previous.Width
    }
    if ($different) {
        return [int][math]::Ceiling($sender.Font.Height * 0.45)
    }
    return 0
}
$measureTrack = {
    param($sender,$eventArgs)
    $eventArgs.ItemHeight = $sender.Font.Height + 2 + (Get-TrackGroupGap $sender $eventArgs.Index)
}
$drawTrack = {
    param($sender,$eventArgs)
    $eventArgs.DrawBackground()
    if ($eventArgs.Index -lt 0 -or $eventArgs.Index -ge $sender.Items.Count) { return }
    $bounds = $eventArgs.Bounds
    $inEditor = ($eventArgs.State -band [Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0
    if (!$inEditor) {
        $gap = Get-TrackGroupGap $sender $eventArgs.Index
        if ($gap) {
            $eventArgs.Graphics.FillRectangle([Drawing.SystemBrushes]::Window,$bounds.X,$bounds.Y,$bounds.Width,$gap)
            $bounds.Y += $gap
            $bounds.Height -= $gap
        }
    }
    $bounds.X += 3
    $bounds.Width -= 6
    $flags = [Windows.Forms.TextFormatFlags]'NoPadding,VerticalCenter,SingleLine,EndEllipsis'
    [Windows.Forms.TextRenderer]::DrawText($eventArgs.Graphics,[string]$sender.Items[$eventArgs.Index].Label,$sender.Font,$bounds,$eventArgs.ForeColor,$flags)
    $eventArgs.DrawFocusRectangle()
}
foreach ($box in @($video,$audio)) {
    $box.DropDownStyle = 'DropDownList'
    $box.DisplayMember = 'Label'
    $box.Font = $listFont
    $box.DrawMode = 'OwnerDrawVariable'
    $box.Add_MeasureItem($measureTrack)
    $box.Add_DrawItem($drawTrack)
    $box.Add_DropDown({
        param($sender,$eventArgs)
        $screen = [Windows.Forms.Screen]::FromControl($sender).WorkingArea
        $below = $screen.Bottom - $sender.PointToScreen([Drawing.Point]::new(0,$sender.Height)).Y
        $height = 0
        for ($i=0; $i -lt $sender.Items.Count; $i++) {
            $rowHeight = $sender.GetItemHeight($i)
            if ($height -gt 0 -and $height + $rowHeight -gt $below - 6) { break }
            $height += $rowHeight
        }
        $sender.DropDownHeight = [math]::Max($sender.ItemHeight,$height) + 2
    })
}
$embedDescription = Add-Control CheckBox (Get-UiText 'Įrašyti aprašymą' 'Embed description') 614 344 153 30
$cancelDownload = Add-Control Button (Get-UiText 'Atšaukti' 'Cancel') 607 268 144 36
$cancelDownload.Enabled = $false
$download = Add-Control Button (Get-UiText 'Atsisiųsti' 'Download') 763 268 157 36
$folder = Add-Control Button (Get-UiText 'Atverti aplanką' 'Open folder') 20 268 150 36
$chooseFolder = Add-Control Button (Get-UiText 'Keisti aplanką…' 'Change folder…') 181 268 165 36
$folderPath = Add-Control Label '' 20 309 900 22
$folderPath.AutoEllipsis = $true
$progress = Add-Control Panel '' 20 334 900 4
$progress.BackColor = [Drawing.Color]::FromArgb(219,228,240)
$progressFill = New-Object Windows.Forms.Panel
$progressFill.BackColor = [Drawing.Color]::FromArgb(43,107,210)
$progressFill.SetBounds(0,0,124,4)
$progress.Controls.Add($progressFill)
$animation = New-Object Windows.Forms.Timer
$animation.Interval = 25
$script:progressOffset = -$progressFill.Width
$animation.Add_Tick({
    $script:progressOffset += 8
    if ($script:progressOffset -ge $progress.ClientSize.Width) { $script:progressOffset = -$progressFill.Width }
    $progressFill.Left = $script:progressOffset
})
$progress.Visible = $false
$itemTitle = Add-Control Label '' 20 346 584 27
$itemTitle.AutoEllipsis = $true
$itemTitle.Font = [Drawing.Font]::new($form.Font,[Drawing.FontStyle]::Bold)
$showDescription = Add-Control Button (Get-UiText 'Rodyti aprašymą' 'View description') 774 344 146 30
$showDescription.Enabled = $false
$logFrame = Add-Control Panel '' 20 380 900 78
$logFrame.BorderStyle = 'FixedSingle'
$logFrame.BackColor = [Drawing.SystemColors]::Window
$log = New-Object Windows.Forms.TextBox
$log.BorderStyle = 'None'
$log.Text = (Get-UiText 'Įklijuok nuorodą ir spausk Rasti formatus.' 'Paste a link and click Find formats.')
$log.AccessibleName = (Get-UiText 'Veiksmų būsena' 'Activity status')
$log.TabStop = $false
$logFrame.Controls.Add($log)
$log.Multiline = $true
$log.SetBounds(8,7,882,62)
$log.ReadOnly = $true
$log.BackColor = [Drawing.SystemColors]::Window
$log.ScrollBars = 'Vertical'
$toolsTitle = Add-Control Label (Get-UiText 'Įrankiai' 'Tools') 20 470 490 22
$toolsTitle.BackColor = [Drawing.Color]::FromArgb(232,239,249)
$installButtons = @()
$form.Add_Paint({
    param($sender,$eventArgs)
    $band = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(232,239,249))
    $line = [Drawing.Pen]::new([Drawing.Color]::FromArgb(204,217,234))
    $top = $checkUpdates.Top - 3
    try {
        $eventArgs.Graphics.FillRectangle($band,0,$top,$sender.ClientSize.Width,($sender.ClientSize.Height-$top))
        $eventArgs.Graphics.DrawLine($line,0,$top,$sender.ClientSize.Width,$top)
    } finally { $band.Dispose(); $line.Dispose() }
})
$checkUpdates = Add-Control Button (Get-UiText 'Tikrinti naujinimus' 'Check for updates') 728 464 192 27
$toolTip = New-Object Windows.Forms.ToolTip
$toolTip.AutoPopDelay = 15000
$toolTip.SetToolTip($originalAudio,(Get-UiText 'Automatiškai rinktis tik takelį, kurį šaltinis pažymėjo originaliu. Išjungus pirmenybė teikiama en-US, tada en-GB. Tai netikrina, ar takelis sukurtas naudojant DI.' 'Automatically choose audio marked as original. When off, prefer en-US, then en-GB. This does not detect AI-generated audio.'))
$script:itemDescription = ''
function Show-ItemDetails($metadata) {
    $title = [string]$metadata.title
    $itemTitle.Text = $title
    $toolTip.SetToolTip($itemTitle,$title)
    $script:itemDescription = [string]$metadata.description
    $showDescription.Enabled = ![string]::IsNullOrWhiteSpace($script:itemDescription)
}
function New-DescriptionDialog([string]$title,[string]$description) {
    $dialog = New-Object Windows.Forms.Form
    $dialog.Text = (Get-UiText 'YouCat | Aprašymas' 'YouCat | Description')
    if ($appIcon) { $dialog.Icon = $appIcon }
    $screen = [Windows.Forms.Screen]::FromControl($form).WorkingArea
    $dialog.ClientSize = [Drawing.Size]::new([math]::Min(900,$screen.Width-75),[math]::Min(640,$screen.Height-100))
    $dialog.MinimumSize = [Drawing.Size]::new(420,300)
    $dialog.StartPosition = 'CenterParent'
    $dialog.Font = $form.Font
    $dialog.BackColor = $form.BackColor

    $heading = New-Object Windows.Forms.Label
    $heading.Text = if ($title) { $title } else { (Get-UiText 'Aprašymas' 'Description') }
    $heading.Dock = 'Top'
    $heading.Height = 66
    $heading.Padding = [Windows.Forms.Padding]::new(20,8,20,7)
    $heading.TextAlign = 'MiddleLeft'
    $heading.Font = [Drawing.Font]::new('Segoe UI',14,[Drawing.FontStyle]::Bold)
    $heading.AutoEllipsis = $true

    $frame = New-Object Windows.Forms.Panel
    $frame.Dock = 'Fill'
    $frame.Padding = [Windows.Forms.Padding]::new(20,0,20,0)
    $body = New-Object Windows.Forms.RichTextBox
    $body.Name = 'DescriptionBody'
    $body.AccessibleName = (Get-UiText 'Įrašo aprašymas' 'Media description')
    $body.Font = [Drawing.Font]::new('Segoe UI',11)
    $body.BackColor = [Drawing.SystemColors]::Window
    $body.ForeColor = $form.ForeColor
    $body.BorderStyle = 'FixedSingle'
    $body.ReadOnly = $true
    $body.DetectUrls = $true
    $body.ScrollBars = 'Vertical'
    $body.Dock = 'Fill'
    $body.Text = $description -replace '\r\n|\r',"`n"
    $sectionFont = [Drawing.Font]::new($body.Font,[Drawing.FontStyle]::Bold)
    try {
        foreach ($match in [regex]::Matches($body.Text,'(?im)^[ \t]*(?:chapters|timestamps|skyriai|featured in this film|sources|šaltiniai)[ \t]*:?[ \t]*(?=\r?$)')) {
            $body.Select($match.Index,$match.Length)
            $body.SelectionFont = $sectionFont
        }
    } finally { $sectionFont.Dispose() }
    $body.Select(0,0)
    $body.ScrollToCaret()
    $body.Add_LinkClicked({
        param($sender,$eventArgs)
        $uri = $null
        if ([uri]::TryCreate($eventArgs.LinkText,[UriKind]::Absolute,[ref]$uri) -and $uri.Scheme -in @('http','https')) {
            try { Start-Process -FilePath $uri.AbsoluteUri }
            catch { [void][Windows.Forms.MessageBox]::Show((Get-UiText 'Nepavyko atidaryti nuorodos.' 'Could not open the link.'),'YouCat') }
        }
    })
    $frame.Controls.Add($body)

    $actions = New-Object Windows.Forms.FlowLayoutPanel
    $actions.Dock = 'Bottom'
    $actions.Height = 61
    $actions.Padding = [Windows.Forms.Padding]::new(16,12,16,8)
    $actions.FlowDirection = 'RightToLeft'
    $actions.WrapContents = $false
    $close = New-Object Windows.Forms.Button
    $close.Text = (Get-UiText 'Uždaryti' 'Close')
    $close.Size = [Drawing.Size]::new(102,32)
    $close.DialogResult = 'Cancel'
    $copy = New-Object Windows.Forms.Button
    $copy.Text = (Get-UiText 'Kopijuoti viską' 'Copy all')
    $copy.Size = [Drawing.Size]::new(150,32)
    $copy.Tag = $body
    $copy.Add_Click({
        param($sender,$eventArgs)
        try {
            [Windows.Forms.Clipboard]::SetText($sender.Tag.Text)
            $sender.Text = (Get-UiText 'Nukopijuota' 'Copied')
        } catch { [void][Windows.Forms.MessageBox]::Show((Get-UiText 'Nepavyko nukopijuoti aprašymo.' 'Could not copy the description.'),'YouCat') }
    })
    $actions.Controls.AddRange(@($close,$copy))
    $dialog.Controls.AddRange(@($frame,$actions,$heading))
    $dialog.CancelButton = $close
    $dialog.ActiveControl = $close
    return $dialog
}
$showDescription.Add_Click({
    $dialog = New-DescriptionDialog $itemTitle.Text $script:itemDescription
    try { [void]$dialog.ShowDialog($form) }
    finally { $dialog.Dispose() }
})
$toolTip.SetToolTip($embedDescription,(@(
    (Get-UiText 'Jei svetainė pateikia aprašymą, YouCat jį įrašo į failo metaduomenis (Synopsis / Description). Reikia FFmpeg.' 'If the source provides a description, YouCat embeds it in the file metadata (Synopsis / Description). Requires FFmpeg.')
    (Get-UiText 'VLC: atidaryk failą, spausk Ctrl+I, tada Papildomi metaduomenys (Extra Metadata).' 'In VLC, open the file, press Ctrl+I, then choose Extra Metadata.')
    (Get-UiText 'Ieškok Synopsis arba Description. Jei tavo VLC versija jų nerodo, naudok MediaInfo (View → Text).' 'Look for Synopsis or Description. If VLC hides these fields, use MediaInfo (View → Text).')
) -join [Environment]::NewLine))
$video.Add_SelectedIndexChanged({
    if ($video.SelectedItem) { $toolTip.SetToolTip($video,[string]$video.SelectedItem.Label) }
    else { $toolTip.SetToolTip($video,'') }
})
$descriptions = @{
    'yt-dlp'=(Get-UiText 'Randa vaizdo bei garso formatus ir atsisiunčia pasirinktus takelius.' 'Finds video and audio formats and downloads the selected tracks.')
    'FFmpeg'=(Get-UiText 'Sujungia atskirus vaizdo ir garso takelius į vieną failą.' 'Merges separate video and audio tracks into one file.')
    'Deno'=(Get-UiText 'Padeda yt-dlp įvykdyti YouTube JavaScript užduotis, kad būtų matomi prieinami formatai.' 'Runs YouTube JavaScript challenges so yt-dlp can discover the available formats.')
    'Firefox'=(Get-UiText 'Pasirenkama naršyklė. Prisijunk per ją, jei nori naudoti savo YouTube Premium paskyrą.' 'Optional browser. Sign in there to use your YouTube Premium account.')
}
$toolTip.SetToolTip($checkUpdates,(Get-UiText 'WinGet patikrina, ar įdiegtiems YouCat įrankiams yra naujinimų.' 'WinGet checks for updates to installed YouCat tools.'))
$packages = [ordered]@{'yt-dlp'='yt-dlp.yt-dlp'; 'FFmpeg'='Gyan.FFmpeg'; 'Deno'='DenoLand.Deno'; 'Firefox'='Mozilla.Firefox'}
$x = 20
foreach ($package in $packages.GetEnumerator()) {
    $button = Add-Control Button ((Get-UiText "Įdiegti " "Install ") + $package.Key) $x 494 216 62
    $button.TextAlign = [Drawing.ContentAlignment]::MiddleCenter
    $button.Tag = [pscustomobject]@{Name=$package.Key; Id=$package.Value; Installed=$false; Update=$false}
    $toolTip.SetToolTip($button,$descriptions[$package.Key])
    $installButtons += $button
    $x += 228
}
function Update-PrimaryStyle($button) {
    $button.BackColor = if ($button.Enabled) { [Drawing.Color]::FromArgb(26,83,176) } else { [Drawing.Color]::FromArgb(222,231,243) }
    $button.ForeColor = if ($button.Enabled) { [Drawing.Color]::White } else { [Drawing.Color]::FromArgb(72,91,117) }
}
foreach ($button in @($scan,$download)) {
    $button.UseVisualStyleBackColor = $false
    $button.FlatStyle = 'Flat'
    $button.FlatAppearance.BorderSize = 0
    $button.FlatAppearance.MouseOverBackColor = [Drawing.Color]::FromArgb(24,70,148)
    $button.FlatAppearance.MouseDownBackColor = [Drawing.Color]::FromArgb(18,57,125)
    $button.Font = [Drawing.Font]::new($form.Font,[Drawing.FontStyle]::Bold)
    $button.Add_EnabledChanged({ param($sender,$eventArgs) Update-PrimaryStyle $sender })
    Update-PrimaryStyle $button
}
$download.Enabled = $false
$script:downloads = Join-Path $env:USERPROFILE 'Downloads'
if ($settingsReadFailed) {
    $log.Text = Get-UiText 'Nepavyko perskaityti nustatymų.' 'Could not read settings.'
} elseif ($savedSettings) {
    try {
        $saved = $savedSettings.DownloadFolder
        $cookies.Checked = $savedSettings.UseFirefox -eq $true
        $preferAv2.Checked = $savedSettings.PreferAv2 -eq $true
        $embedDescription.Checked = $savedSettings.EmbedDescription -eq $true
        if ($null -ne $savedSettings.OriginalAudio) { $originalAudio.Checked = $savedSettings.OriginalAudio -eq $true }
        if ($saved -and [IO.Path]::IsPathRooted($saved)) { $script:downloads = $saved }
    } catch { $log.Text = (Get-UiText 'Nepavyko perskaityti išsaugoto atsisiuntimo aplanko.' 'Could not read the saved download folder.') }
}
function Show-DownloadFolder {
    $folderPath.Text = (Get-UiText "Atsisiuntimo aplankas: $script:downloads" "Download folder: $script:downloads")
    $toolTip.SetToolTip($folderPath,$script:downloads)
}
function Save-DownloadFolder([string]$path) {
    $directory = Split-Path -Parent $settingsFile
    [void][IO.Directory]::CreateDirectory($directory)
    @{
        DownloadFolder = $path
        UseFirefox = $cookies.Checked
        PreferAv2 = $preferAv2.Checked
        EmbedDescription = $embedDescription.Checked
        OriginalAudio = $originalAudio.Checked
        Language = if ($language.SelectedIndex -eq 1) { 'en' } else { 'lt' }
    } | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8 -ErrorAction Stop
    $script:downloads = $path
    Show-DownloadFolder
}
Show-DownloadFolder
$language.Add_SelectedIndexChanged({
    try {
        Save-DownloadFolder $script:downloads
        $selectedLanguage = if ($language.SelectedIndex -eq 1) { 'en' } else { 'lt' }
        if ($selectedLanguage -ne $uiLanguage) {
            $log.Text = if ($selectedLanguage -eq 'en') {
                'Language saved. Reopen YouCat to switch to English.'
            } else {
                'Kalba išsaugota. Iš naujo paleisk YouCat, kad įjungtum lietuvių kalbą.'
            }
        } elseif ($script:ready) {
            $log.Text = Get-UiText 'Pasirink formatą ir spausk Atsisiųsti.' 'Select a format and click Download.'
        } else {
            $log.Text = Get-UiText 'Įklijuok nuorodą ir spausk Rasti formatus.' 'Paste a link and click Find formats.'
        }
    } catch { $log.Text = (Get-UiText 'Nepavyko išsaugoti nustatymų: ' 'Could not save settings: ') + $_.Exception.Message }
})
function Select-DownloadFolder {
    $dialog = New-Object Windows.Forms.FolderBrowserDialog
    $dialog.Description = (Get-UiText 'Pasirink, kur YouCat išsaugos atsisiuntimus' 'Choose where YouCat will save downloads')
    if (Test-Path -LiteralPath $script:downloads -PathType Container) { $dialog.SelectedPath = $script:downloads }
    try {
        if ($dialog.ShowDialog($form) -ne 'OK') { return $false }
        Save-DownloadFolder $dialog.SelectedPath
        return $true
    } catch { $log.Text = $_.Exception.Message; return $false }
    finally { $dialog.Dispose() }
}
function Confirm-DownloadFolder {
    if (Test-Path -LiteralPath $script:downloads -PathType Container) { return $true }
    $log.Text = (Get-UiText 'Išsaugotas atsisiuntimo aplankas nepasiekiamas. Pasirink kitą aplanką.' 'The saved download folder is unavailable. Choose another folder.')
    return (Select-DownloadFolder)
}
foreach ($setting in @($cookies,$preferAv2,$embedDescription,$originalAudio)) {
    $setting.Add_CheckedChanged({
        try { Save-DownloadFolder $script:downloads }
        catch { $log.Text = (Get-UiText 'Nepavyko išsaugoti nustatymų: ' 'Could not save settings: ') + $_.Exception.Message }
    })
}
$chooseFolder.Add_Click({ [void](Select-DownloadFolder) })
$folder.Add_Click({
    if (Confirm-DownloadFolder) { Invoke-Item -LiteralPath $script:downloads }
})

$timer = New-Object Windows.Forms.Timer
$timer.Interval = 250
$script:ready = $false

function Find-Tool([string]$name) {
    $exe = "$name.exe"
    $command = Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    if ($name -eq 'Firefox') {
        foreach ($scope in @('HKCU','HKLM')) {
            $key = Get-Item -LiteralPath "${scope}:\Software\Microsoft\Windows\CurrentVersion\App Paths\firefox.exe" -ErrorAction SilentlyContinue
            if ($key) {
                $path = $key.GetValue('')
                if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) { return $path }
            }
        }
        foreach ($base in @($env:ProgramFiles,${env:ProgramFiles(x86)},$env:LOCALAPPDATA)) {
            if (!$base) { continue }
            $path = Join-Path $base 'Mozilla Firefox\firefox.exe'
            if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
        }
    }
}
function Refresh-ToolStatus {
    foreach ($button in $installButtons) {
        $tool = $button.Tag
        $tool.Installed = [bool](Find-Tool $tool.Name) -or $tool.Update
        $button.Text = if ($tool.Update) { (Get-UiText "Atnaujinti $($tool.Name)" "Update $($tool.Name)") } elseif ($tool.Installed) { $tool.Name + [Environment]::NewLine + (Get-UiText 'Įdiegta' 'Installed') } else { (Get-UiText "Įdiegti $($tool.Name)" "Install $($tool.Name)") }
    }
}
function Find-Downloader {
    $command = Get-Command yt-dlp.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $link = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\yt-dlp.exe'
    if (Test-Path -LiteralPath $link) { return $link }
    throw (Get-UiText 'Įdiek yt-dlp: winget install --id yt-dlp.yt-dlp -e' 'Install yt-dlp: winget install --id yt-dlp.yt-dlp -e')
}

function Set-Busy($busy) {
    foreach ($control in (@($url,$scan,$cookies,$preferAv2,$playlist,$video,$audio,$checkUpdates,$chooseFolder,$embedDescription,$fromItem,$toItem,$originalAudio) + $installButtons)) { $control.Enabled = !$busy }
    foreach ($filter in @($formatFilter,$resolutionFilter,$codecFilter)) { $filter.Enabled = !$busy -and $script:ready -and $filter.Items.Count -gt 1 }
    $download.Enabled = !$busy -and $script:ready -and ($null -ne $video.SelectedItem)
    $form.AcceptButton = $scan
    $cancelDownload.Enabled = $busy -and !$script:cancelRequested -and $script:mode -in @('single-download','playlist-download')
    $progress.Visible = $busy
    if ($busy) {
        $script:progressOffset = -$progressFill.Width
        $progressFill.Left = $script:progressOffset
        if ($script:mode -in @('playlist-download','single-download')) { $progressFill.Left = 0; $progressFill.Width = 0 }
        else { $progressFill.Width = 124; $animation.Start() }
    } else { $animation.Stop() }
}

function Start-JobProcess($mode, [string[]]$options, [string]$executable) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = if ($executable) { $executable } else { Find-Downloader }
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    if ($mode -in @('install','updates')) {
        $argsList = $options
    } else {
        $playlistOption = if ($playlist.Checked) { '--yes-playlist' } else { '--no-playlist' }
        $argsList = @('--ignore-config',$playlistOption,'--encoding','utf-8')
        if ($cookies.Checked) { $argsList += @('--cookies-from-browser','firefox') }
        $argsList += $options
        $argsList += @('--',$script:target)
    }
    # Quote each Windows argv element, including embedded quotes and final backslashes.
    $info.Arguments = ($argsList | ForEach-Object {
        '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
    }) -join ' '
    $script:process = [Diagnostics.Process]::Start($info)
    if ($mode -in @('playlist-download','single-download')) {
        $script:downloadJob = [IntPtr]::Zero
        try {
            if (!('MytProcessGroup' -as [type])) {
                Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class MytProcessGroup {
    [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
    public static extern IntPtr CreateJobObject(IntPtr attributes, string name);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool TerminateJobObject(IntPtr job, uint exitCode);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool CloseHandle(IntPtr handle);
}
'@
            }
            $job = [MytProcessGroup]::CreateJobObject([IntPtr]::Zero,$null)
            if ($job -ne [IntPtr]::Zero) {
                try {
                    if ([MytProcessGroup]::AssignProcessToJobObject($job,$process.Handle)) { $script:downloadJob = $job }
                } finally {
                    if ($script:downloadJob -eq [IntPtr]::Zero) { [void][MytProcessGroup]::CloseHandle($job) }
                }
            }
        } catch { $script:downloadJob = [IntPtr]::Zero }
        $script:playlistReaders = @(
            [pscustomobject]@{Stream=$process.StandardOutput; Pending=$process.StandardOutput.ReadLineAsync(); Errors=$false}
            [pscustomobject]@{Stream=$process.StandardError; Pending=$process.StandardError.ReadLineAsync(); Errors=$true}
        )
    } else {
        $script:stdout = $process.StandardOutput.ReadToEndAsync()
        $script:stderr = $process.StandardError.ReadToEndAsync()
    }
    $script:cancelRequested = $false
    $script:mode = $mode
    Set-Busy $true
    $timer.Start()
}

function Select-PreferredVideo {
    $choices = @($video.Items | Where-Object Id)
    $av2 = @($choices | Where-Object { $_.CodecRank -eq 2 })
    $other = @($choices | Where-Object { $_.CodecRank -ne 2 })
    if ($preferAv2.Checked -and $av2.Count) { $choices = $av2 }
    elseif ($other.Count) { $choices = $other }
    $preferred = $choices | Sort-Object Height,Width,Fps,CodecRank,Bitrate -Descending | Select-Object -First 1
    if ($preferred) { $video.SelectedItem = $preferred }
    elseif ($video.Items.Count) { $video.SelectedIndex = 0 }
}
$preferAv2.Add_CheckedChanged({ if ($script:ready -and !$playlist.Checked) { Select-PreferredVideo } })

function Apply-VideoFilters {
    $container = [string]$formatFilter.SelectedItem
    $resolution = [string]$resolutionFilter.SelectedItem
    $codecName = [string]$codecFilter.SelectedItem
    $video.BeginUpdate()
    try {
        $video.Items.Clear()
        $matching = @($script:videoFormats | Where-Object {
            if (!$_.Id) {
                $container -eq (Get-UiText 'Visi' 'All') -and $resolution -eq (Get-UiText 'Visi' 'All') -and $codecName -eq (Get-UiText 'Visi' 'All')
            } else {
                ($container -eq (Get-UiText 'Visi' 'All') -or $_.Container -eq $container) -and
                ($resolution -eq (Get-UiText 'Visi' 'All') -or "$($_.Height)p" -eq $resolution) -and
                ($codecName -eq (Get-UiText 'Visi' 'All') -or $_.Codec -eq $codecName)
            }
        })
        $videoOnly = @($matching | Where-Object { $_.Id -and !$_.HasAudio })
        $hasSeparateAudio = $audio.Items.Count -gt 2
        $hasOriginalSeparateAudio = [bool]($audio.Items | Where-Object OriginalAudio | Select-Object -First 1)
        foreach ($item in $matching) {
            $keepOriginal = $originalAudio.Checked -and $item.OriginalAudio -and !$hasOriginalSeparateAudio
            if ($item.HasAudio -and !$keepOriginal -and $item.Width -gt 0 -and $item.Height -gt 0 -and $hasSeparateAudio) {
                $equivalent = $videoOnly | Where-Object {
                    $_.Width -eq $item.Width -and $_.Height -eq $item.Height -and $_.Fps -ge $item.Fps
                } | Select-Object -First 1
                if ($equivalent) { continue }
            }
            [void]$video.Items.Add($item)
        }
        Select-PreferredVideo
        $download.Enabled = $script:ready -and ($null -ne $video.SelectedItem)
        if ($script:ready) {
            $log.Text = if ($video.Items.Count) { (Get-UiText 'Pasirink vaizdo bei garso takelius ir spausk Atsisiųsti.' 'Select video and audio tracks and click Download.') } else { (Get-UiText 'Pagal pasirinktus filtrus vaizdo takelių nerasta. Pakeisk filtrus.' 'No video tracks match the selected filters. Change the filters.') }
        }
    } finally { $video.EndUpdate() }
}
foreach ($filter in @($formatFilter,$resolutionFilter,$codecFilter)) {
    $filter.Add_SelectedIndexChanged({ if ($script:ready) { Apply-VideoFilters } })
}
function Get-SizeLabel($format,$duration) {
    $bytes = [double]$format.filesize
    $estimated = $false
    if ($bytes -le 0) {
        $estimated = $true
        $bytes = [double]$format.filesize_approx
    }
    if ($bytes -le 0 -and $duration -gt 0) {
        $rate = if ($format.tbr -gt 0) { $format.tbr } elseif ($format.abr -gt 0) { $format.abr } else { $format.vbr }
        if ($rate -gt 0) { $bytes = $rate * 1000 / 8 * $duration }
    }
    if ($bytes -le 0) { return '—' }
    $prefix = if ($estimated) { '~' } else { '' }
    if ($bytes -ge 1GB) { return ('{0}{1:0.##} GiB' -f $prefix,($bytes / 1GB)) }
    if ($bytes -ge 1MB) { return ('{0}{1:0.##} MiB' -f $prefix,($bytes / 1MB)) }
    return ('{0}{1:0.##} KiB' -f $prefix,($bytes / 1KB))
}
function Get-AudioPreference([string]$base) {
    return "$base[language~='(?i)^en-US$']/$base[language~='(?i)^en-GB$']/$base[language~='(?i)^en(?:[-_].+)?$']/$base"
}
$originalNotePattern = '(?i)(?<!non-)\boriginal\b'
function Get-AutomaticAudioSelector([string]$base) {
    if (!$originalAudio.Checked) { return (Get-AudioPreference $base) }
    $marked = "$base[format_note~='$originalNotePattern']"
    return "$marked[format_id!~='(?i)drc']/$marked"
}
function Get-AutomaticAudioLabel {
    if ($originalAudio.Checked) { return (Get-UiText 'Automatiškai: tik originaliu pažymėtas garsas' 'Auto: only audio marked as original') }
    return (Get-UiText 'Automatiškai: en-US, en-GB, kita anglų kalba arba prieinamas garsas' 'Auto: en-US, en-GB, other English, or available audio')
}
$originalAudio.Add_CheckedChanged({
    if (!$audio.Items.Count) { return }
    $index = $audio.SelectedIndex
    $audio.Items[0] = [pscustomobject]@{Id=''; Label=(Get-AutomaticAudioLabel)}
    if ($index -ge 0) { $audio.SelectedIndex = $index }
    if ($script:ready -and !$playlist.Checked) {
        $previousId = $video.SelectedItem.Id
        Apply-VideoFilters
        $previous = $video.Items | Where-Object Id -eq $previousId | Select-Object -First 1
        if ($previous) { $video.SelectedItem = $previous }
    }
})
function Set-Formats($metadata) {
    $script:ready = $false
    $video.Items.Clear()
    $audio.Items.Clear()
    [void]$video.Items.Add([pscustomobject]@{Id=''; Label=(Get-UiText 'Tik garsas' 'Audio only'); HasAudio=$false})
    [void]$audio.Items.Add([pscustomobject]@{Id=''; Label=(Get-AutomaticAudioLabel)})
    [void]$audio.Items.Add([pscustomobject]@{Id='none'; Label=(Get-UiText 'Be garso' 'No audio')})
    $formats = @($metadata.formats)
    if (!$metadata.formats -and $metadata.format_id) { $formats = @($metadata) }
    foreach ($format in $formats) {
        if (!$format.format_id -or $format.format_id -notmatch '^[\w.-]+$' -or $format.vcodec -eq 'images' -or $format.ext -eq 'mhtml') { continue }
        $id = [string]$format.format_id
        $isAudioFile = $format.ext -in @('aac','alac','flac','m4a','mp3','oga','ogg','opus','wav','wma')
        $isVideoFile = $format.ext -in @('avi','flv','mkv','mov','mp4','mpeg','mpg','m4v','ts','webm','wmv')
        $hasVideo = ($format.vcodec -and $format.vcodec -ne 'none') -or (!$format.vcodec -and $isVideoFile -and !$isAudioFile)
        $size = Get-SizeLabel $format $metadata.duration
        $codec = switch -Regex ([string]$format.vcodec) {
            '^(av02|av2)([.]|$)' { 'AV2'; break }
            '^(av01|av1)([.]|$)' { 'AV1'; break }
            '^(vp09|vp9)([.]|$)' { 'VP9'; break }
            '^(avc1|avc3|h264)([.]|$)' { 'H.264'; break }
            '^(hev1|hvc1|hevc|h265)([.]|$)' { 'HEVC'; break }
            '^(vvc1|vvi1|vvc|h266)([.]|$)' { 'VVC'; break }
            default { [string]$format.vcodec }
        }
        if ($hasVideo) {
            $hasAudio = [bool](($format.acodec -and $format.acodec -ne 'none') -or (!$format.acodec -and !$format.vcodec -and $isVideoFile))
            $rate = if ($format.tbr) { "$([math]::Round($format.tbr)) kb/s" } else { '—' }
            $note = ([string]$format.format_note).Trim()
            if ($format.height -gt 0 -and $note -notmatch '\b\d{2,5}p(?:\d+)?\b') {
                $qualityLabel = "$($format.height)p"
                if ($format.fps -gt 30) { $qualityLabel += [string][math]::Round($format.fps) }
                $note = "$qualityLabel $note".Trim()
            }
            if ($hasAudio) { $note = ($note + (Get-UiText ' · su garsu' ' · with audio')).Trim() }
            $displayResolution = if ($format.resolution) { $format.resolution } elseif ($format.width -and $format.height) { "$($format.width)x$($format.height)" } else { '—' }
            $displayCodec = if ($codec) { $codec } else { '—' }
            $label = $videoColumnPattern -f $id,$size,$displayResolution,$format.ext,$displayCodec,$rate,$note
            [void]$video.Items.Add([pscustomobject]@{Id=$id; Label=$label; HasAudio=$hasAudio; OriginalAudio=($hasAudio -and $format.format_note -match $originalNotePattern); Container=[string]$format.ext; Codec=$codec; Height=[int]$format.height; Width=[int]$format.width; Fps=[double]$format.fps; Bitrate=[double]$format.tbr; CodecRank=(@{AV2=2; AV1=1}[$codec])})
        } elseif (($format.acodec -and $format.acodec -ne 'none') -or (!$format.acodec -and $isAudioFile)) {
            $bitrate = if ($format.abr -gt 0) { [double]$format.abr } else { [double]$format.tbr }
            $rate = if ($bitrate -gt 0) { "$([math]::Round($bitrate)) kb/s" } else { '—' }
            $audioCodec = switch -Regex ([string]$format.acodec) {
                '^mp4a\.' { 'AAC'; break }
                '^opus$' { 'Opus'; break }
                '^vorbis$' { 'Vorbis'; break }
                default { [string]$format.acodec }
            }
            $label = '{0,-14} {1,12}  {2,-12} {3,-5} {4,-10} {5,10}  {6}' -f $id,$size,$format.language,$format.ext,$audioCodec,$rate,$format.format_note
            $language = ([string]$format.language).Trim().Replace('_','-')
            $languageRank = switch -Regex ($language) {
                '^en-US$' { 0; break }
                '^en-GB$' { 1; break }
                '^en(?:-.+)?$' { 2; break }
                '^$|^und$' { 4; break }
                default { 3 }
            }
            [void]$audio.Items.Add([pscustomobject]@{Id=$id; Label=$label; Language=$language; LanguageRank=$languageRank; Bitrate=$bitrate; OriginalAudio=($format.format_note -match $originalNotePattern)})
        }
    }
    if ($audio.Items.Count -gt 2) {
        $tracks = @($audio.Items | Select-Object -Skip 2 | Sort-Object LanguageRank,Language,@{Expression='Bitrate';Descending=$true})
        while ($audio.Items.Count -gt 2) { $audio.Items.RemoveAt(2) }
        foreach ($track in $tracks) { [void]$audio.Items.Add($track) }
    }
    if ($video.Items.Count -eq 1 -and $audio.Items.Count -eq 2) { throw (Get-UiText 'Tinkamų formatų nerasta.' 'No supported formats found.') }
    $script:videoFormats = @($video.Items | Where-Object Id | Sort-Object Height,Width,Fps,Bitrate -Descending)
    $script:videoFormats += @($video.Items | Where-Object { !$_.Id })
    $formatFilter.Items.Clear()
    [void]$formatFilter.Items.Add((Get-UiText 'Visi' 'All'))
    foreach ($ext in ($script:videoFormats | Where-Object Container | Select-Object -ExpandProperty Container | Sort-Object -Unique)) {
        [void]$formatFilter.Items.Add($ext.ToUpperInvariant())
    }
    $resolutionFilter.Items.Clear()
    [void]$resolutionFilter.Items.Add((Get-UiText 'Visi' 'All'))
    foreach ($height in ($script:videoFormats | Where-Object Height -GT 0 | Select-Object -ExpandProperty Height | Sort-Object -Unique -Descending)) {
        [void]$resolutionFilter.Items.Add("${height}p")
    }
    $codecFilter.Items.Clear()
    [void]$codecFilter.Items.Add((Get-UiText 'Visi' 'All'))
    foreach ($codecName in ($script:videoFormats | Where-Object Codec | Select-Object -ExpandProperty Codec | Sort-Object -Unique)) {
        [void]$codecFilter.Items.Add($codecName)
    }
    $codecFilter.SelectedIndex = 0
    $formatFilter.SelectedIndex = 0
    $resolutionFilter.SelectedIndex = 0
    Apply-VideoFilters
    $audio.SelectedIndex = 0
    $script:ready = $true
    Show-ItemDetails $metadata
    $log.Text = (Get-UiText 'Pasirink formatą ir spausk Atsisiųsti.' 'Select a format and click Download.')
}

foreach ($button in $installButtons) {
    $button.Add_Click({
        param($sender,$eventArgs)
        try {
            $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
            if (!$winget) { throw (Get-UiText 'Nerastas WinGet. Įdiek App Installer iš Microsoft Store.' 'WinGet was not found. Install App Installer from the Microsoft Store.') }
            $tool = $sender.Tag
            if ($tool.Installed -and !$tool.Update) { $log.Text = (Get-UiText "$($tool.Name) aptiktas. Naujinimų ieškok mygtuku Tikrinti naujinimus." "$($tool.Name) is installed. Click Check for updates to update it."); return }
            $verb = if ($tool.Update) { 'upgrade' } else { 'install' }
            $script:activeTool = $tool
            $log.Text = (Get-UiText "Vykdoma: $($tool.Name)…" "Running: $($tool.Name)…")
            Start-JobProcess install @($verb,'--id',[string]$tool.Id,'--exact','--accept-package-agreements','--accept-source-agreements','--disable-interactivity') $winget.Source
        } catch { $log.Text = $_.Exception.Message }
    })
}
$checkUpdates.Add_Click({
    try {
        $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
        if (!$winget) { throw (Get-UiText 'Nerastas WinGet. Įdiek App Installer iš Microsoft Store.' 'WinGet was not found. Install App Installer from the Microsoft Store.') }
        $log.Text = (Get-UiText 'Tikrinami įrankių naujinimai…' 'Checking for tool updates…')
        Start-JobProcess updates @('list','--upgrade-available','--accept-source-agreements','--disable-interactivity') $winget.Source
    } catch { $log.Text = $_.Exception.Message }
})
function Get-DownloadTarget([uri]$uri,[bool]$wholePlaylist) {
    if (!$wholePlaylist) { return $uri.AbsoluteUri }
    $hostName = $uri.Host
    if ($hostName -ne 'youtu.be' -and $hostName -ne 'youtube.com' -and !$hostName.EndsWith('.youtube.com',[StringComparison]::OrdinalIgnoreCase)) {
        return $uri.AbsoluteUri
    }
    foreach ($pair in $uri.Query.TrimStart('?').Split('&')) {
        $parts = $pair -split '=',2
        if ($parts.Count -ne 2 -or [uri]::UnescapeDataString($parts[0]) -ne 'list') { continue }
        $listId = [uri]::UnescapeDataString($parts[1])
        if ($listId -match '^[A-Za-z0-9_-]+$') {
            return ('https://www.youtube.com/playlist?list=' + $listId)
        }
    }
    return $uri.AbsoluteUri
}
function Show-PlaylistProgress([string]$activity) {
    $done = $script:playlistFiles.Count
    $log.Text = (Get-UiText "Paruošta: $done iš $script:playlistTotal. $activity" "Completed: $done of $script:playlistTotal. $activity")
    if ($done) {
        $recent = $script:playlistFiles | Select-Object -Last 2 | ForEach-Object { Split-Path -Leaf $_ }
        $log.AppendText([Environment]::NewLine + ($recent -join [Environment]::NewLine))
    }
    $log.SelectionStart = 0
    $log.ScrollToCaret()
    $progressFill.Left = 0
    $progressFill.Width = [int]($progress.ClientSize.Width * [math]::Min(1.0,$done / [math]::Max(1,$script:playlistTotal)))
}

function Get-JobDownloadFolder([bool]$extractAudio = $false) {
    $script:downloadStage = $null
    if (!$embedDescription.Checked -and !$extractAudio) { return $script:downloads }
    $script:downloadStage = Join-Path $script:downloads ('.myt-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($script:downloadStage)
    return $script:downloadStage
}
function Get-DestinationPath([string]$path) {
    $stageRoot = [IO.Path]::GetFullPath($script:downloadStage).TrimEnd('\') + '\'
    $sourcePath = [IO.Path]::GetFullPath($path)
    if (!$sourcePath.StartsWith($stageRoot,[StringComparison]::OrdinalIgnoreCase)) { throw (Get-UiText "Netikėtas laikino failo kelias: $path" "Unexpected temporary file path: $path") }
    return (Join-Path $script:downloads $sourcePath.Substring($stageRoot.Length))
}
function Publish-DownloadedFile([string]$path) {
    if (![IO.File]::Exists($path)) { throw (Get-UiText "Galutinis failas nerastas: $path" "Final file not found: $path") }
    if (!$script:downloadStage) { return $path }
    $destination = Get-DestinationPath $path
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $destination))
    try {
        # File.Move never replaces an existing destination.
        [IO.File]::Move($path,$destination)
    } catch [IO.IOException] {
        if (![IO.File]::Exists($destination)) { throw }
        [void]$script:existingPaths.Add($destination)
        [IO.File]::Delete($path)
    }
    return $destination
}
function Confirm-DownloadTools([bool]$merge,[bool]$extractAudio) {
    if (($merge -or $extractAudio -or $embedDescription.Checked) -and !(Find-Tool 'ffmpeg')) {
        throw (Get-UiText 'Šiam veiksmui reikia FFmpeg. Spausk „Įdiegti FFmpeg“.' 'This action requires FFmpeg. Click “Install FFmpeg”.')
    }
    if ($extractAudio -and !(Find-Tool 'ffprobe')) {
        throw (Get-UiText 'Garsui išskirti reikia ffprobe. Įdiek FFmpeg rinkinį su ffprobe.' 'Extracting audio requires ffprobe. Install an FFmpeg build that includes ffprobe.')
    }
}
function Start-Download([string]$mode,[string[]]$options,[bool]$extractAudio,[int]$first = 1,[int]$last = 0) {
    $script:existingPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $script:checkingExisting = $false
    try {
        $checkFolder = Get-JobDownloadFolder $extractAudio
        $options = @('-P',$checkFolder) + $options
        if ($script:downloadStage) {
            # Only simulate format selection when there are earlier YouCat outputs to compare.
            $depth = if ($mode -eq 'playlist-download') { 1 } else { 0 }
            $possibleDuplicate = Get-ChildItem -LiteralPath $script:downloads -File -Depth $depth -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match ' \[[^\r\n]+\] \[[^\r\n]+\]\.[^.]+$' } | Select-Object -First 1
            if ($possibleDuplicate) {
                $script:checkingExisting = $true
                $script:downloadOptions = $options
                $script:downloadFirst = $first
                $script:downloadLast = $last
                $script:extractingAudio = $extractAudio
                $script:existingEntries = @{}
                $log.Text = (Get-UiText 'Tikrinama, kurie failai jau yra…' 'Checking for existing files…')
                $options += @('--simulate','--print','video:MYT_CHECK %(.{playlist_index,filename,acodec})j')
            }
        }
        if ($mode -eq 'playlist-download') {
            $stop = if ($last) { [string]$last } else { '' }
            $options += @('--playlist-items',"${first}:$stop")
        }
        Start-JobProcess $mode $options
    } catch {
        Clear-DownloadStage
        throw
    }
}
function Record-ExistingFile([string]$json) {
    $entry = ConvertFrom-Json -InputObject $json -ErrorAction Stop
    if (!$entry.filename) { return }
    $destination = Get-DestinationPath $entry.filename
    if ($script:extractingAudio -and [IO.Path]::GetExtension($destination) -notin @('.aiff','.alac','.flac','.m4a','.mka','.mp3','.ogg','.opus','.wav','.wma')) {
        # Check only predictable conversions. FFmpeg can inspect and convert other codecs after download.
        $extension = switch -Regex ([string]$entry.acodec) {
            '^(?:aac$|mp4a\.40(?:\.|$))' { 'm4a'; break }
            '^opus$' { 'opus'; break }
            '^vorbis$' { 'ogg'; break }
            '^flac$' { 'flac'; break }
            '^mp3$' { 'mp3'; break }
        }
        if (!$extension) { return }
        $destination = [IO.Path]::ChangeExtension($destination,$extension)
    }
    if (![IO.File]::Exists($destination)) { return }
    if ($script:mode -eq 'single-download') {
        $script:singleFile = $destination
    } elseif ($entry.playlist_index -ge $script:downloadFirst -and
              (!$script:downloadLast -or $entry.playlist_index -le $script:downloadLast)) {
        $script:existingEntries[[int]$entry.playlist_index] = $destination
    }
}
function Get-RemainingPlaylistRanges {
    $start = $script:downloadFirst
    foreach ($index in ($script:existingEntries.Keys | Sort-Object)) {
        if ($index -gt $start) { '{0}:{1}' -f $start,($index - 1) }
        $start = $index + 1
    }
    if (!$script:downloadLast) { "${start}:" }
    elseif ($start -le $script:downloadLast) { "${start}:$script:downloadLast" }
}
function Format-TransferAmount([long]$bytes) {
    if ($bytes -ge 1GB) { return ('{0:0.##} GiB' -f ($bytes / 1GB)) }
    if ($bytes -ge 1MB) { return ('{0:0.##} MiB' -f ($bytes / 1MB)) }
    return ('{0:0.##} KiB' -f ($bytes / 1KB))
}
function Read-SingleMessage([string]$line,[bool]$isError) {
    if ($line -match '^MYT_SINGLE (\S+) (\S+) (\S+) (\S+)$') {
        $videoCodec = $Matches[1]
        $audioCodec = $Matches[2]
        $received = 0L
        $total = 0L
        if (![long]::TryParse($Matches[3],[ref]$received)) { return }
        $track = if ($videoCodec -eq 'none' -and $audioCodec -ne 'none') { (Get-UiText 'Garso takelis' 'Audio track') }
            elseif ($videoCodec -notin @('none','NA') -and $audioCodec -eq 'none') { (Get-UiText 'Vaizdo takelis' 'Video track') }
            else { (Get-UiText 'Failas' 'File') }
        $count = Format-TransferAmount $received
        if ([long]::TryParse($Matches[4],[ref]$total) -and $total -gt 0) {
            $ratio = [math]::Min(1.0,$received / $total)
            $animation.Stop()
            $progressFill.Left = 0
            $progressFill.Width = [int]($progress.ClientSize.Width * $ratio)
            $status = if ($received -ge $total) { (Get-UiText 'Gauta' 'Received') } else { (Get-UiText 'Siunčiama' 'Downloading') }
            $log.Text = '{0}: {1} · {2} / {3} ({4:0} %)' -f $status,$track,$count,(Format-TransferAmount $total),(100*$ratio)
        } else {
            if (!$animation.Enabled) { $progressFill.Width = 124; $animation.Start() }
            $log.Text = (Get-UiText "Siunčiama: $track · gauta $count" "Downloading: $track · received $count")
        }
    } elseif (!$isError -and $line -match '^MYT_DONE (.+)$') {
        $script:singleFile = Publish-DownloadedFile ([string](ConvertFrom-Json ('[' + $Matches[1] + ']') -ErrorAction Stop))
    } elseif ($isError -and $line -match 'ERROR:') { $script:playlistErrors.Add($line) }
}

function Read-PlaylistMessage([string]$line,[bool]$isError) {
    if ($line -match '^MYT_BEGIN (\S+) (.+)$') {
        $index = $Matches[1]
        $title = [string](ConvertFrom-Json ('[' + $Matches[2] + ']'))
        $script:playlistIndex = $index
        $script:playlistCurrent = "$index. $title"
        Show-PlaylistProgress (Get-UiText "Siunčiama: $script:playlistCurrent" "Downloading: $script:playlistCurrent")
    } elseif ($line -match '^MYT_BYTES (\S+) (\S+) (\S+)$') {
        if ($Matches[1] -ne $script:playlistIndex) { return }
        $received = 0L
        $total = 0L
        if ([long]::TryParse($Matches[2],[ref]$received)) {
            $count = '{0:0.##} MiB' -f ($received / 1MB)
            if ([long]::TryParse($Matches[3],[ref]$total) -and $total -gt 0) {
                $count += ' / {0:0.##} MiB ({1:0} %)' -f ($total / 1MB),([math]::Min(100.0,100*$received/$total))
            }
            Show-PlaylistProgress (Get-UiText "Siunčiama: $script:playlistCurrent | takelis: $count" "Downloading: $script:playlistCurrent | track: $count")
        }
    } elseif (!$isError -and $line -match '^MYT_DONE (.+)$') {
        $path = Publish-DownloadedFile ([string](ConvertFrom-Json ('[' + $Matches[1] + ']') -ErrorAction Stop))
        if ($path -and !$script:playlistFiles.Contains($path)) { $script:playlistFiles.Add($path) }
        Show-PlaylistProgress (Get-UiText 'Įrašas išsaugotas.' 'Item saved.')
    } elseif ($isError -and $line -match 'ERROR:') {
        $script:playlistErrors.Add($line)
        Show-PlaylistProgress (Get-UiText 'Vieno įrašo atsisiųsti nepavyko.' 'Could not download an item.')
    }
}

function Set-PlaylistFormats($metadata) {
    $script:playlistCount = @($metadata.entries).Count
    if ($metadata._type -ne 'playlist') { throw (Get-UiText 'Ši nuoroda neatidaro grojaraščio. Išjunk varnelę, jei siuntiesi vieną įrašą.' 'This link does not open a playlist. Clear the checkbox to download a single item.') }
    $entries = @($metadata.entries | Where-Object { $_ })
    if (!$entries.Count) { throw (Get-UiText 'Grojaraštyje nerasta prieinamų įrašų.' 'No available items in this playlist.') }
    foreach ($filter in @($formatFilter,$resolutionFilter,$codecFilter)) {
        $filter.Items.Clear()
        [void]$filter.Items.Add((Get-UiText 'Visi' 'All'))
        $filter.SelectedIndex = 0
    }
    $video.Items.Clear()
    $audio.Items.Clear()
    foreach ($quality in @(@{Id='2160'; Label=(Get-UiText 'Iki 4K (2160p)' 'Up to 4K (2160p)')},@{Id='1080'; Label=(Get-UiText 'Iki 1080p' 'Up to 1080p')},@{Id='720'; Label=(Get-UiText 'Iki 720p' 'Up to 720p')},@{Id='audio'; Label=(Get-UiText 'Tik garsas' 'Audio only')})) {
        [void]$video.Items.Add([pscustomobject]$quality)
    }
    [void]$audio.Items.Add([pscustomobject]@{Id='';Label=(Get-AutomaticAudioLabel)})
    $video.SelectedIndex = 1
    $audio.SelectedIndex = 0
    $script:ready = $true
    Show-ItemDetails $metadata
    $log.Text = (Get-UiText "Įrašų: $($entries.Count). Pasirink bendrą kokybę ir spausk Atsisiųsti." "Items: $($entries.Count). Select a quality and click Download.")
}

$scan.Add_Click({
    try {
        Show-ItemDetails $null
        $script:ready = $false
        $download.Enabled = $false
        $video.Items.Clear()
        $audio.Items.Clear()
        $parsed = $null
        if (![uri]::TryCreate($url.Text.Trim(),[UriKind]::Absolute,[ref]$parsed) -or $parsed.Scheme -notin @('http','https')) {
            throw (Get-UiText 'Įklijuok visą nuorodą, prasidedančią https:// arba http://.' 'Paste a complete URL starting with https:// or http://.')
        }
        $script:target = Get-DownloadTarget $parsed $playlist.Checked
        $log.Text = (Get-UiText 'Ieškoma formatų…' 'Finding formats…')
        if ($playlist.Checked) {
            $log.Text = (Get-UiText 'Skaitomas grojaraštis…' 'Reading playlist…')
            Start-JobProcess scan @('--flat-playlist','--dump-single-json','--skip-download')
        } else {
            Start-JobProcess scan @('--dump-single-json','--skip-download')
        }
    } catch { $log.Text = $_.Exception.Message }
})
foreach ($control in @($url,$cookies,$playlist)) {
    $handler = {
        Show-ItemDetails $null
        $hadFormats = $script:ready
        $script:ready = $false
        $download.Enabled = $false
        $video.Items.Clear()
        $audio.Items.Clear()
        $script:videoFormats = @()
        foreach ($filter in @($formatFilter,$resolutionFilter,$codecFilter)) {
            $filter.Items.Clear()
            [void]$filter.Items.Add((Get-UiText 'Visi' 'All'))
            $filter.SelectedIndex = 0
            $filter.Enabled = $false
        }
        if ($hadFormats) { $log.Text = (Get-UiText 'Pakeitei nuorodą arba atsisiuntimo režimą. Spausk Rasti formatus dar kartą.' 'The link or download mode changed. Click Find formats again.') }
    }
    if ($control -eq $url) { $control.Add_TextChanged($handler) } else { $control.Add_CheckedChanged($handler) }
}
$download.Add_Click({
    try {
        if (!(Confirm-DownloadFolder)) { return }
        $v = $video.SelectedItem
        $a = $audio.SelectedItem.Id
        $preferredAudio = Get-AutomaticAudioSelector 'ba'
        if ($playlist.Checked) {
            $first = [int]$fromItem.Value
            $last = [int]$toItem.Value
            if ($last -ne 0 -and $last -lt $first) { throw (Get-UiText 'Laukelis „Iki“ turi būti 0 arba ne mažesnis už „Nuo“.' 'The “To” value must be 0 or at least the “From” value.') }
            if ($first -gt $script:playlistCount) { throw (Get-UiText 'Pradinis numeris viršija grojaraščio įrašų skaičių.' 'The starting number exceeds the playlist item count.') }
            $end = if ($last -gt 0) { [math]::Min($last,$script:playlistCount) } else { $script:playlistCount }
            $script:playlistTotal = $end - $first + 1
            $script:playlistFiles = New-Object 'System.Collections.Generic.List[string]'
            $script:playlistErrors = New-Object 'System.Collections.Generic.List[string]'
            $script:playlistIndex = $null
            $script:playlistCurrent = (Get-UiText 'Laukiama įrašo…' 'Waiting for an item…')
            $extractAudio = $v.Id -eq 'audio'
            $options = @('--no-overwrites','--no-post-overwrites','--no-quiet','--progress','--newline','--progress-delta','0.5',
                '--print','before_dl:MYT_BEGIN %(playlist_index)s %(title)j',
                '--print','after_move:MYT_DONE %(filepath)j',
                '--progress-template','download:MYT_BYTES %(info.playlist_index)s %(progress.downloaded_bytes)s %(progress.total_bytes,progress.total_bytes_estimate)s')
            $options += @('-o','%(playlist_title,playlist_id|Grojaraštis)s/%(playlist_index)03d - %(title)s [%(id)s] [%(format_id)s].%(ext)s','--windows-filenames','--no-abort-on-error')
            if ($extractAudio) {
                $selection = "$preferredAudio/$(Get-AutomaticAudioSelector 'b')"
                $options += @('--extract-audio','--audio-format','best')
            } else {
                $limit = [int]$v.Id
                $combined = Get-AutomaticAudioSelector "b[height<=?$limit]"
                $selection = "bv[height<=$limit]+($preferredAudio)/$combined"
                if ($preferAv2.Checked) { $selection = "bv[vcodec~='^(av02|av2)'][height<=$limit]+($preferredAudio)/$selection" }
                $options += @('--merge-output-format','mkv')
            }
            Confirm-DownloadTools (!$extractAudio) $extractAudio
            if ($embedDescription.Checked) { $options += '--embed-metadata' }
            Show-PlaylistProgress (Get-UiText 'Laukiama pirmo įrašo…' 'Waiting for the first item…')
            Start-Download playlist-download ($options + @('-f',$selection)) $extractAudio $first $last
            return
        }
        $extractAudio = $false
        $originalOnly = $originalAudio.Checked -and !$a
        $hasOriginalAudio = [bool]($audio.Items | Where-Object OriginalAudio | Select-Object -First 1)
        if (!$v.Id) {
            if ($a -eq 'none') { throw (Get-UiText 'Pasirink vaizdą arba garso takelį.' 'Select a video or audio track.') }
            if ($a) { $selection = $a }
            elseif ($originalOnly -and !$hasOriginalAudio) {
                if (!($script:videoFormats | Where-Object OriginalAudio)) { throw (Get-UiText 'Šaltinis nepateikia takelio, pažymėto originaliu. Pakeisk garso pasirinkimą.' 'The source provides no track marked as original. Change the audio selection.') }
                $selection = Get-AutomaticAudioSelector 'b'
                $extractAudio = $true
            }
            elseif ($audio.Items.Count -gt 2) { $selection = $preferredAudio }
            elseif ($script:videoFormats | Where-Object HasAudio) {
                $selection = "$preferredAudio/$(Get-AutomaticAudioSelector 'b')"
                $extractAudio = $true
            } else { throw (Get-UiText 'Šaltinis nepateikia garso takelio.' 'The source provides no audio track.') }
        } elseif ($a -eq 'none') {
            if ($v.HasAudio) { throw (Get-UiText 'Vaizdui be garso pasirink formatą be integruoto takelio.' 'For video without audio, select a video-only format.') }
            $selection = $v.Id
        } elseif ($v.HasAudio) {
            if ($a) { throw (Get-UiText 'Atskiram garso takeliui pasirink vaizdo formatą be integruoto garso.' 'To use a separate audio track, select a video-only format.') }
            if ($originalOnly -and !$v.OriginalAudio) { throw (Get-UiText 'Integruotas garsas nepažymėtas originaliu. Pasirink vaizdą be integruoto garso arba išjunk originalaus garso parinktį.' 'The included audio is not marked as original. Select a video-only format or turn off original audio only.') }
            $selection = $v.Id
        } else {
            if ($originalOnly -and !$hasOriginalAudio) { throw (Get-UiText 'Šaltinis nepateikia atskiro takelio, pažymėto originaliu. Pakeisk garso pasirinkimą.' 'The source provides no separate audio track marked as original. Change the audio selection.') }
            if (!$a -and $audio.Items.Count -eq 2) {
                $selection = $v.Id
            } else {
                if (!$a) { $a = "($preferredAudio)" }
                $selection = "$($v.Id)+$a"
            }
        }
        $merge = $selection.Contains('+')
        Confirm-DownloadTools $merge $extractAudio
        $log.Text = (Get-UiText 'Siunčiama…' 'Downloading…')
        $script:singleFile = ''
        $script:playlistErrors = New-Object 'System.Collections.Generic.List[string]'
        $options = @('--no-overwrites','--no-post-overwrites','--no-quiet','--progress','--newline','--progress-delta','0.5',
            '--print','after_move:MYT_DONE %(filepath)j',
            '-o','%(title)s [%(id)s] [%(format_id)s].%(ext)s','--windows-filenames',
            '--progress-template','download:MYT_SINGLE %(info.vcodec)s %(info.acodec)s %(progress.downloaded_bytes)s %(progress.total_bytes,progress.total_bytes_estimate)s')
        if ($merge) { $options += @('--merge-output-format','mkv') }
        if ($extractAudio) { $options += @('--extract-audio','--audio-format','best') }
        if ($embedDescription.Checked) { $options += '--embed-metadata' }
        Start-Download single-download ($options + @('-f',$selection)) $extractAudio
    } catch { $log.Text = $_.Exception.Message }
})
$cancelDownload.Add_Click({
    if (!$timer.Enabled -or $mode -notin @('single-download','playlist-download') -or $process.HasExited -or $script:cancelRequested) { return }
    try {
        if ($script:downloadJob -ne [IntPtr]::Zero -and [MytProcessGroup]::TerminateJobObject($script:downloadJob,1)) {
            $script:cancelRequested = $true
            $cancelDownload.Enabled = $false
            $log.Text = (Get-UiText 'Atšaukiamas atsisiuntimas…' 'Cancelling the download…')
            return
        }
        $info = New-Object Diagnostics.ProcessStartInfo
        $info.FileName = Join-Path ([Environment]::SystemDirectory) 'taskkill.exe'
        $info.Arguments = '/PID {0} /T /F' -f $process.Id
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $script:cancelProcess = [Diagnostics.Process]::Start($info)
        $script:cancelRequested = $true
        $cancelDownload.Enabled = $false
        $log.Text = (Get-UiText 'Atšaukiamas atsisiuntimas…' 'Cancelling the download…')
    } catch { $log.Text = (Get-UiText 'Nepavyko atšaukti: ' 'Could not cancel: ') + $_.Exception.Message }
})
function Release-DownloadProcess {
    if ($script:cancelProcess) { $script:cancelProcess.Dispose(); $script:cancelProcess = $null }
    if ($script:downloadJob -ne [IntPtr]::Zero) {
        [void][MytProcessGroup]::CloseHandle($script:downloadJob)
        $script:downloadJob = [IntPtr]::Zero
    }
    $script:process.Dispose()
}
function Clear-DownloadStage {
    if ($script:downloadStage -and [IO.Directory]::Exists($script:downloadStage)) {
        $selectionFile = Join-Path $script:downloadStage 'remaining-items.conf'
        try { [IO.File]::Delete($selectionFile) } catch [IO.IOException],[UnauthorizedAccessException] {}
        # Remove only empty directories created for this job; keep partial files on failure.
        $children = Get-ChildItem -LiteralPath $script:downloadStage -Directory -Recurse -ErrorAction SilentlyContinue | Sort-Object { $_.FullName.Length } -Descending
        foreach ($child in $children) {
            try { [IO.Directory]::Delete($child.FullName) } catch [IO.IOException],[UnauthorizedAccessException] {}
        }
        try { [IO.Directory]::Delete($script:downloadStage) } catch [IO.IOException],[UnauthorizedAccessException] {}
    }
    $script:downloadStage = $null
}
function Complete-StreamingDownload {
    $timer.Stop()
    Release-DownloadProcess
    Clear-DownloadStage
    Set-Busy $false
}
function Resume-DownloadAfterCheck {
    $script:checkingExisting = $false
    $options = $script:downloadOptions
    if ($script:mode -eq 'single-download') {
        if ($script:singleFile -and [IO.File]::Exists($script:singleFile)) {
            [void]$script:existingPaths.Add($script:singleFile)
            return $false
        }
        $script:singleFile = ''
        $log.Text = (Get-UiText 'Siunčiama…' 'Downloading…')
    } else {
        foreach ($index in @($script:existingEntries.Keys | Sort-Object)) {
            $path = $script:existingEntries[$index]
            if ([IO.File]::Exists($path)) {
                [void]$script:existingPaths.Add($path)
                $script:playlistFiles.Add($path)
            } else { $script:existingEntries.Remove($index) }
        }
        if ($process.ExitCode -eq 0 -and $script:playlistFiles.Count -ge $script:playlistTotal) { return $false }
        $ranges = @(Get-RemainingPlaylistRanges)
        if (!$ranges.Count) { return $false }
        # A long playlist can exceed the Windows command-line limit.
        $selectionFile = Join-Path $script:downloadStage 'remaining-items.conf'
        [IO.File]::WriteAllText($selectionFile,('--playlist-items ' + ($ranges -join ',')))
        $options += @('--config-locations',$selectionFile)
        Show-PlaylistProgress (Get-UiText 'Laukiama kito įrašo…' 'Waiting for the next item…')
    }
    Release-DownloadProcess
    Start-JobProcess $script:mode $options
    return $true
}
$timer.Add_Tick({
    if ($mode -in @('playlist-download','single-download')) {
        $processFinished = $false
        try {
            if ($script:cancelProcess -and $script:cancelProcess.HasExited) {
                $cancelCode = $script:cancelProcess.ExitCode
                $script:cancelProcess.Dispose()
                $script:cancelProcess = $null
                if ($cancelCode -ne 0 -and !$process.HasExited) {
                    $script:cancelRequested = $false
                    $cancelDownload.Enabled = $true
                    $log.Text = (Get-UiText 'Nepavyko sustabdyti atsisiuntimo. Gali bandyti dar kartą.' 'Could not stop the download. You can try again.')
                }
            }
            foreach ($reader in $script:playlistReaders) {
                for ($i=0; $i -lt 100 -and $reader.Pending -and $reader.Pending.IsCompleted; $i++) {
                    try {
                        $line = $reader.Pending.GetAwaiter().GetResult()
                        if ($null -eq $line) { $reader.Pending = $null; break }
                        $reader.Pending = $reader.Stream.ReadLineAsync()
                    } catch {
                        $reader.Pending = $null
                        $reader.Stream.Dispose()
                        $script:playlistErrors.Add($_.Exception.Message)
                        break
                    }
                    try {
                        if ($script:checkingExisting) {
                            if (!$script:cancelRequested -and !$reader.Errors -and $line -match '^MYT_CHECK (.+)$') {
                                Record-ExistingFile $Matches[1]
                            }
                            continue
                        }
                        if ($line -match '^\[download\]\s+(.+?)\s+has already been downloaded\s*$') {
                            [void]$script:existingPaths.Add($Matches[1].Trim('"'))
                        }
                        if ($script:cancelRequested -and $line -notmatch '^MYT_DONE ') { continue }
                        if ($mode -eq 'single-download') { Read-SingleMessage $line $reader.Errors }
                        else { Read-PlaylistMessage $line $reader.Errors }
                    } catch {
                        if (!$script:checkingExisting) {
                            $script:playlistErrors.Add($_.Exception.Message)
                            if ($mode -eq 'playlist-download') { Show-PlaylistProgress (Get-UiText 'Vieno įrašo išsaugoti nepavyko.' 'Could not save an item.') }
                        }
                    }
                }
            }
            if (!$process.HasExited -or ($script:playlistReaders | Where-Object Pending)) { return }
            $processFinished = $true
            if ($script:cancelRequested) {
                $files = if ($mode -eq 'playlist-download') { @($script:playlistFiles | ForEach-Object { Split-Path -Leaf $_ }) }
                          elseif (!$script:checkingExisting -and $script:singleFile) { @($script:singleFile) }
                $log.Text = if ($files) {
                    (@((Get-UiText 'Atsisiuntimas atšauktas. Paruošti failai:' 'Download cancelled. Completed files:')) + @($files)) -join [Environment]::NewLine
                } else { (Get-UiText 'Atsisiuntimas atšauktas.' 'Download cancelled.') }
                Complete-StreamingDownload
                return
            }
            $exitCode = $process.ExitCode
            if ($script:checkingExisting) {
                $script:playlistErrors.Clear()
                if (Resume-DownloadAfterCheck) { return }
                $exitCode = 0
            }
            if ($mode -eq 'single-download') {
                if ($exitCode -ne 0 -or $script:playlistErrors.Count -or ![IO.File]::Exists($script:singleFile)) {
                    $summary = (Get-UiText 'Atsisiuntimo užbaigti nepavyko.' 'Could not complete the download.')
                    if ($script:playlistErrors.Count) { $summary += [Environment]::NewLine + ($script:playlistErrors -join [Environment]::NewLine) }
                    $log.Text = $summary
                } else {
                    $heading = if ($script:existingPaths.Contains($script:singleFile)) { (Get-UiText 'Failas jau yra.' 'File already exists.') } else { (Get-UiText 'Išsaugota:' 'Saved:') }
                    $log.Text = "$heading$([Environment]::NewLine)$script:singleFile"
                }
                Complete-StreamingDownload
                return
            }
            $done = $script:playlistFiles.Count
            $existing = @($script:playlistFiles | Where-Object { $script:existingPaths.Contains($_) }).Count
            $newFiles = $done - $existing
            $heading = (Get-UiText "Grojaraštis baigtas. Paruošta: $done iš $script:playlistTotal. Naujai išsaugota: $newFiles. Jau buvo: $existing." "Playlist finished. Completed: $done of $script:playlistTotal. Newly saved: $newFiles. Already present: $existing.")
            if ($exitCode -ne 0 -or $done -lt $script:playlistTotal -or $script:playlistErrors.Count) {
                $heading += (Get-UiText ' Kai kurie įrašai neparuošti.' ' Some items could not be completed.')
            }
            $log.Text = (@($heading) + @($script:playlistFiles | ForEach-Object { Split-Path -Leaf $_ }) + @($script:playlistErrors)) -join [Environment]::NewLine
        } catch {
            $log.Text = $_.Exception.Message
            if (!$processFinished) { return }
        }
        Complete-StreamingDownload
        return
    }
    if (!$process.HasExited -or !$stdout.IsCompleted -or !$stderr.IsCompleted) { return }
    $timer.Stop()
    try {
        $result = $stdout.GetAwaiter().GetResult()
        $errors = $stderr.GetAwaiter().GetResult()
        if ($mode -eq 'updates') {
            # WinGet reports APPINSTALLER_CLI_ERROR_NO_APPLICATIONS_FOUND for an empty list.
            if ($process.ExitCode -notin @(0,-1978335212)) { throw (Get-UiText "$result $errors [kodas $($process.ExitCode)]" "$result $errors [code $($process.ExitCode)]") }
            $names = foreach ($button in $installButtons) {
                $tool = $button.Tag
                $tool.Update = $result -match ('(?im)(?<!\S)' + [regex]::Escape($tool.Id) + '(?!\S)')
                if ($tool.Update) { $tool.Name }
            }
            Refresh-ToolStatus
            $log.Text = if ($names) { (Get-UiText 'Yra naujinimų: ' 'Updates available: ') + ($names -join ', ') } else { (Get-UiText 'YouCat įrankių naujinimų nerasta.' 'No updates found for YouCat tools.') }
            return
        }
        if ($mode -eq 'install') {
            $details = ($result + [Environment]::NewLine + $errors).Trim()
            if ($process.ExitCode -ne 0) { throw (Get-UiText "$details [kodas $($process.ExitCode)]" "$details [code $($process.ExitCode)]") }
            $pathParts = @($env:Path)
            foreach ($scope in @('Machine','User')) { $pathParts += [Environment]::GetEnvironmentVariable('Path',$scope) }
            $env:Path = (($pathParts -join ';').Split(';') | Where-Object { $_ } | Select-Object -Unique) -join ';'
            $script:activeTool.Update = $false
            Refresh-ToolStatus
            $log.Text = (Get-UiText "WinGet baigė diegimą.$([Environment]::NewLine)$details" "WinGet finished the installation.$([Environment]::NewLine)$details")
            return
        }
        if ($process.ExitCode -ne 0) { throw ($errors.Trim() + (Get-UiText " [kodas $($process.ExitCode)]" " [code $($process.ExitCode)]")) }
        if ($mode -eq 'scan') {
            $metadata = ConvertFrom-Json -InputObject $result
            if ($playlist.Checked) {
                Set-PlaylistFormats $metadata
                return
            }
            if ($metadata._type -in @('playlist','multi_video')) { throw 'Jei nori siųstis grojaraštį, pažymėk Visas grojaraštis.' }
            Set-Formats $metadata
        } else { $log.Text = (Get-UiText "Išsaugota:$([Environment]::NewLine)$($result.Trim())" "Saved:$([Environment]::NewLine)$($result.Trim())") }
    } catch { $log.Text = $_.Exception.Message }
    finally { $process.Dispose(); Set-Busy $false }
})
$form.Add_FormClosing({
    param($sender,$eventArgs)
    if ($timer.Enabled) {
        $eventArgs.Cancel = $true
        [void][Windows.Forms.MessageBox]::Show((Get-UiText 'Palauk, kol bus baigtas dabartinis veiksmas.' 'Wait for the current operation to finish.'),'YouCat')
    }
})
Refresh-ToolStatus
$form.Add_Shown({
    if (!(Confirm-DownloadFolder)) { return }
    if (!(Test-Path -LiteralPath $settingsFile -PathType Leaf)) {
        try { Save-DownloadFolder $script:downloads }
        catch { $log.Text = (Get-UiText 'Nepavyko išsaugoti nustatymų: ' 'Could not save settings: ') + $_.Exception.Message }
    }
})
[void]$form.ShowDialog()
$timer.Dispose()
$animation.Dispose()
$toolTip.Dispose()
$form.Dispose()
if ($appIcon) { $appIcon.Dispose() }



