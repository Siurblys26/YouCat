$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Assert-True([bool]$condition,[string]$message) {
    if (!$condition) { throw $message }
}
foreach ($tool in @('yt-dlp.exe','ffmpeg.exe','ffprobe.exe')) {
    [void](Get-Command $tool -CommandType Application)
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$testRoot = Join-Path $tempRoot ('myt-test-' + [guid]::NewGuid().ToString('N').Substring(0,8))
[void][IO.Directory]::CreateDirectory($testRoot)
try {
    $script:fixture = Join-Path $testRoot 'fixture.json'
    $script:fixtureOptions = @()
    $testSettings = Join-Path $testRoot 'settings.json'
    [IO.File]::WriteAllText($testSettings,'{"Language":"lt","OriginalAudio":false}')
    $source = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\YouCat.ps1') -Raw -Encoding UTF8
    $testIconPath = Join-Path $PSScriptRoot '..\YouCat.ico'
    # Keep the real process and event handlers. Supply offline input and omit the modal dialog.
    $source = $source.Replace('[void]$form.ShowDialog()','return')
    $source = $source.Replace('Join-Path $PSScriptRoot ''settings.json''','$testSettings')
    $source = $source.Replace('Join-Path $PSScriptRoot ''YouCat.ico''','$testIconPath')
    $source = $source.Replace('$argsList += @(''--'',$script:target)',
        '$argsList += @(''--enable-file-urls'',''--no-clean-info-json'',''--load-info-json'',$script:fixture) + $script:fixtureOptions')
    $app = [scriptblock]::Create($source)
    foreach ($event in @(@('scan','Add_Click','scanTest'),@('download','Add_Click','downloadTest'),@('timer','Add_Tick','tickTest'))) {
        $expression = $app.Ast.Find({
            param($node)
            $node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and
                $node.Expression.Extent.Text -eq ('$' + $event[0]) -and $node.Member.Value -eq $event[1]
        },$true)
        Set-Variable -Name $event[2] -Value $expression.Arguments[0].ScriptBlock.GetScriptBlock()
    }
    . $app
    Assert-True ($appIcon -and [object]::ReferenceEquals($form.Icon,$appIcon)) 'The YouCat window icon was not loaded.'

    function Wait-Download {
        $timeout = [Diagnostics.Stopwatch]::StartNew()
        while ($timer.Enabled -and $timeout.Elapsed.TotalSeconds -lt 25) {
            Start-Sleep -Milliseconds 25
            & $tickTest
            if ($timer.Enabled -and $script:playlistErrors.Count -and !$script:process.HasExited) {
                Assert-True (!$download.Enabled) 'Download was enabled during an active job.'
                $script:observedActiveError = $true
            }
        }
        Assert-True (!$timer.Enabled) "The job did not finish. $($log.Text)"
    }
    function Write-Fixture($metadata) {
        [IO.File]::WriteAllText($script:fixture,($metadata | ConvertTo-Json -Depth 10))
    }
    function Scan-Fixture {
        & $scanTest
        Wait-Download
        Assert-True $download.Enabled "Format scan failed. $($log.Text)"
    }

    $url.Text = 'https://example.invalid/video'
    $sample = Join-Path $testRoot 'sample.mp4'
    $sample2 = Join-Path $testRoot 'sample2.mp4'
    ffmpeg.exe -hide_banner -loglevel error -f lavfi -i color=c=black:s=64x64:r=5 -f lavfi -i anullsrc=r=44100:cl=mono -t 0.4 -c:v mpeg4 -c:a aac $sample
    Assert-True ($LASTEXITCODE -eq 0) 'Could not generate the local video.'
    [IO.File]::Copy($sample,$sample2)
    $format = @{url=([uri]$sample).AbsoluteUri; format_id='av'; ext='mp4'; vcodec='mpeg4'; acodec='aac'; height=64; width=64}
    $media = @{id='abc'; title='First'; description='Local fixture'; webpage_url=$url.Text; extractor='generic'; extractor_key='Generic'; formats=@($format)}
    Write-Fixture $media

    $script:downloads = Join-Path $testRoot 'single'
    [void][IO.Directory]::CreateDirectory($script:downloads)
    $embedDescription.Checked = $true
    Scan-Fixture
    & $downloadTest
    Wait-Download
    $output = Join-Path $script:downloads 'First [abc] [av].mp4'
    Assert-True ([IO.File]::Exists($output) -and $log.Text.StartsWith('Išsaugota:')) "Saved file is missing. $($log.Text)"
    $hash = (Get-FileHash -LiteralPath $output).Hash
    [IO.File]::Move($sample,"$sample.hidden")
    & $downloadTest
    Wait-Download
    Assert-True ($log.Text.StartsWith('Failas jau yra.') -and (Get-FileHash -LiteralPath $output).Hash -eq $hash) "Existing file was not skipped. $($log.Text)"
    [IO.File]::Move("$sample.hidden",$sample)
    'PASS: existing file skipped without fetching media or modifying the output'

    $video.SelectedIndex = $video.Items.Count - 1
    & $downloadTest
    Wait-Download
    $extracted = Join-Path $script:downloads 'First [abc] [av].m4a'
    Assert-True ([IO.File]::Exists($extracted)) "Audio extraction did not create an M4A. $($log.Text)"
    [IO.File]::Move($sample,"$sample.hidden")
    & $downloadTest
    Wait-Download
    Assert-True ($log.Text.StartsWith('Failas jau yra.') -and $script:singleFile -eq $extracted) "Existing extracted audio was not skipped. $($log.Text)"
    [IO.File]::Move("$sample.hidden",$sample)
    'PASS: existing extracted audio skipped using its final extension'

    $videoOnly = $format.Clone()
    $videoOnly.format_id = 'v'
    $videoOnly.acodec = 'none'
    $audioOnly = $format.Clone()
    $audioOnly.format_id = 'a'
    $audioOnly.vcodec = 'none'
    $separateTracks = $media.Clone()
    $separateTracks.formats = @($videoOnly,$audioOnly)
    Write-Fixture $separateTracks
    $embedDescription.Checked = $false
    Scan-Fixture
    $findTool = ${function:Find-Tool}
    function Find-Tool([string]$name) { if ($name -ne 'ffmpeg') { & $findTool $name } }
    & $downloadTest
    Assert-True (!$timer.Enabled -and $log.Text -like '*reikia FFmpeg*') "Download started without FFmpeg. $($log.Text)"
    ${function:Find-Tool} = $findTool

    $emptyTools = Join-Path $testRoot 'empty-tools'
    [void][IO.Directory]::CreateDirectory($emptyTools)
    $script:fixtureOptions = @('--ffmpeg-location',$emptyTools)
    & $downloadTest
    Wait-Download
    Assert-True ($log.Text -like '*Galutinis failas nerastas*') "A missing merged file was not reported. $($log.Text)"
    'PASS: FFmpeg guard and missing final file detection'

    $other = $media.Clone()
    $other.id = 'def'
    $other.title = 'Second'
    $otherFormat = $format.Clone()
    $otherFormat.url = ([uri]$sample2).AbsoluteUri
    $other.formats = @($otherFormat)
    Write-Fixture @{_type='playlist'; title='Batch'; id='batch'; extractor='generic'; extractor_key='Generic'; entries=@($media,$other)}
    $playlist.Checked = $true
    $embedDescription.Checked = $true
    $script:fixtureOptions = @('--sleep-interval','1')
    $script:downloads = Join-Path $testRoot 'playlist'
    $obstruction = Join-Path $script:downloads 'Batch\001 - First [abc] [av].mp4'
    [void][IO.Directory]::CreateDirectory($obstruction)
    Scan-Fixture
    $script:observedActiveError = $false
    & $downloadTest
    Wait-Download
    $second = Join-Path $script:downloads 'Batch\002 - Second [def] [av].mp4'
    Assert-True ($script:observedActiveError -and [IO.File]::Exists($second) -and $log.Text -like '*Paruošta: 1 iš 2*') "Playlist did not continue after a publish error. $($log.Text)"
    'PASS: playlist continues after a publish error and keeps the UI busy'

    [IO.Directory]::Delete($obstruction)
    [IO.File]::Move($sample2,"$sample2.hidden")
    & $downloadTest
    Wait-Download
    Assert-True ([IO.File]::Exists($obstruction) -and [IO.File]::Exists($second) -and $log.Text -like '*Naujai išsaugota: 1. Jau buvo: 1.*') "Playlist did not skip the existing entry. $($log.Text)"
    'PASS: playlist downloads only the missing entry'

    [IO.File]::Move($sample,"$sample.hidden")
    & $downloadTest
    Wait-Download
    Assert-True ($log.Text -like '*Naujai išsaugota: 0. Jau buvo: 2.*') "Complete playlist was not skipped. $($log.Text)"
    'PASS: playlist with all files present does not fetch media'
} finally {
    if ($timer) { $timer.Dispose() }
    if ($animation) { $animation.Dispose() }
    if ($toolTip) { $toolTip.Dispose() }
    if ($form) { $form.Dispose() }
    if ($appIcon) { $appIcon.Dispose() }
    if ([IO.Directory]::Exists($testRoot) -and [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($testRoot)) -eq $tempRoot) {
        [IO.Directory]::Delete($testRoot,$true)
    }
}
