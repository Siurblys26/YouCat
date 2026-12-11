# YouCat v0.1

YouCat is a Windows video and audio downloader with English and Lithuanian interfaces. You can select formats and tracks, download individual items or playlists, and embed a source description in the saved file.

## Run on Windows

1. Download and extract the project ZIP.
2. Run `YouCat.lnk`. Keep the shortcut, `YouCat.exe` and the other files together in the extracted folder. You can also run `Launch YouCat.cmd`.
3. Install missing tools using the buttons at the bottom of the window. YouCat uses WinGet to install yt-dlp, FFmpeg and Deno. Firefox is optional for browser sign-in.
4. Paste a URL, click **Find formats**, pick a format, and click **Download**.

Choose **English** or **Lietuvių** at the top right and reopen the app to apply the change.

## Settings

YouCat saves local preferences in `settings.json`. Git ignores this file because it can contain your download folder. To set preferences manually before launching, copy `settings.example.json` to `settings.json`. Leave `DownloadFolder` empty to use the current user's Downloads folder.

## Local tests

With yt-dlp, FFmpeg and ffprobe installed, run this from the project directory:

```powershell
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File tests/Test-Downloads.ps1
```

The tests use local media and work without a YouTube connection.
