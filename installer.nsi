Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
Name "Afterdark Spotify Desktop"
OutFile "dist\Afterdark-Spotify-${VERSION}-Setup.exe"
InstallDir "$LOCALAPPDATA\Afterdark\SpotifyNative"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_TEXT "Open Afterdark Spotify"
!define MUI_FINISHPAGE_RUN_FUNCTION LaunchAfterdark
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
Function LaunchAfterdark
  Exec '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Launch-Native.ps1"'
FunctionEnd
Function .onInit
  StrCpy $INSTDIR "$LOCALAPPDATA\Afterdark\SpotifyNative"
FunctionEnd
Function un.onInit
  StrCmp $INSTDIR "$LOCALAPPDATA\Afterdark\SpotifyNative" verified
  MessageBox MB_ICONSTOP "Unexpected installation folder. Removal stopped."
  Abort
  verified:
FunctionEnd
Section "Install"
  SetShellVarContext current
  IfSilent 0 checkProcess
  IfFileExists "$INSTDIR\installed-version.txt" checkProcess
  SetErrorLevel 1
  Abort
  checkProcess:
  nsExec::ExecToStack '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "if (Get-Process -Name AfterdarkSpotifyNative -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"'
  Pop $0
  Pop $1
  ${If} $0 != 0
    IfSilent +2 0
    MessageBox MB_ICONSTOP "Close Afterdark before installing. Normal Spotify may remain running."
    SetErrorLevel 1
    Abort
  ${EndIf}
  ; Never modify the browser profile or force-close a browser.
  IfSilent 0 browserReady
  nsExec::ExecToStack '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "if (Get-Process -Name chrome -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"'
  Pop $0
  Pop $1
  ${If} $0 != 0
    SetErrorLevel 1
    Abort
  ${EndIf}
  browserReady:
  ; Stop only the current user's helper from this installation, after all preflight guards.
  InitPluginsDir
  SetOutPath "$PLUGINSDIR"
  File /oname=Stop-IconBridge.ps1 "${SOURCE}\Stop-IconBridge.ps1"
  nsExec::ExecToStack '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PLUGINSDIR\Stop-IconBridge.ps1" -InstallDir "$INSTDIR"'
  Pop $0
  Pop $1
  ${If} $0 != 0
    IfSilent +2 0
    MessageBox MB_ICONSTOP "The Afterdark icon helper could not be closed. Close Spotify and retry."
    SetErrorLevel 1
    Abort
  ${EndIf}
  SetOutPath "$INSTDIR"
  File /r "${SOURCE}\*.*"
  StrCpy $1 ""
  IfSilent 0 +2
  StrCpy $1 "-AutoUpdate"
  ExecWait '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -ExecutionPolicy Bypass -File "$INSTDIR\Setup.ps1" $1' $0
  ${If} $0 != 0
    SetErrorLevel 1
    Abort
  ${EndIf}
  WriteUninstaller "$INSTDIR\Uninstall-Afterdark.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "DisplayName" "Afterdark Spotify Desktop"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "UninstallString" '"$INSTDIR\Uninstall-Afterdark.exe"'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "Publisher" "Afterdark"
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "NoRepair" 1
  ; On-demand, current-user icon selection only. No service or listener.
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-icon" "" "URL:Afterdark Spotify icon selection"
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-icon" "URL Protocol" ""
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-icon" "AfterdarkInstallPath" "$INSTDIR"
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-update" "" "URL:Afterdark Spotify update settings"
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-update" "URL Protocol" ""
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-update" "AfterdarkInstallPath" "$INSTDIR"
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-update\shell\open\command" "" '"$WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Manage-Updates.ps1" "%1"'
  WriteRegStr HKCU "Software\Classes\afterdark-spotify-icon\shell\open\command" "" '"$WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\Apply-Icon-Link.ps1" "%1"'
  ; Remove only the superseded Afterdark executable payload after successful setup.
  RMDir /r "$INSTDIR\app"
  CreateDirectory "$SMPROGRAMS\Afterdark"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Enable themes.lnk"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify - Enable web themes.lnk" "$INSTDIR\Approve-Themes.cmd"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify - Choose Chrome profile.lnk" "$INSTDIR\Choose-Chrome-Profile.cmd"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify - Change shortcut icon.lnk" "$INSTDIR\Set-Shortcut-Icon.cmd"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Check for Updates.lnk" "$INSTDIR\Check-For-Updates.cmd"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify - Automatic updates.lnk" "$INSTDIR\Manage-Updates.cmd"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Readme.lnk" "$INSTDIR\README.txt"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify - Replace existing Spotify.lnk" "$INSTDIR\Replace-Spotify.cmd"
SectionEnd
Section "Uninstall"
  SetShellVarContext current
  nsExec::ExecToStack '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "if (Get-Process -Name AfterdarkSpotifyNative -ErrorAction SilentlyContinue) { exit 1 } else { exit 0 }"'
  Pop $0
  Pop $1
  ${If} $0 != 0
    MessageBox MB_ICONSTOP "Close Afterdark before uninstalling."
    Abort
  ${EndIf}
  ExecWait '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$INSTDIR\Remove-Setup.ps1"' $0
  ${If} $0 != 0
    MessageBox MB_ICONSTOP "Update task removal failed; files preserved."
    Abort
  ${EndIf}
  Delete "$DESKTOP\Afterdark Spotify Native.lnk"
  Delete "$DESKTOP\Afterdark Spotify - Theme Studio.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify Native.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Check for Updates.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Automatic updates.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Readme.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Replace existing Spotify.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Enable themes.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Enable web themes.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Web Player.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Theme Studio.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Choose Chrome profile.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify - Change shortcut icon.lnk"
  RMDir "$SMPROGRAMS\Afterdark"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative"
  ReadRegStr $0 HKCU "Software\Classes\afterdark-spotify-icon" "AfterdarkInstallPath"
  StrCmp $0 "$INSTDIR" 0 +2
  DeleteRegKey HKCU "Software\Classes\afterdark-spotify-icon"
  ReadRegStr $0 HKCU "Software\Classes\afterdark-spotify-update" "AfterdarkInstallPath"
  StrCmp $0 "$INSTDIR" 0 +2
  DeleteRegKey HKCU "Software\Classes\afterdark-spotify-update"
  ; Only remove Afterdark files; never remove Chrome profile or Spotify.
  RMDir /r "$INSTDIR\app"
  RMDir /r "$INSTDIR\extension"
  Delete "$INSTDIR\ChromeProfiles.ps1"
  Delete "$INSTDIR\Choose-Chrome-Profile.ps1"
  Delete "$INSTDIR\Choose-Chrome-Profile.cmd"
  Delete "$INSTDIR\Approve-Themes.ps1"
  Delete "$INSTDIR\Approve-Themes.cmd"
  Delete "$INSTDIR\Set-Shortcut-Icon.ps1"
  Delete "$INSTDIR\Apply-Icon-Link.ps1"
  Delete "$INSTDIR\Stop-IconBridge.ps1"
  Delete "$INSTDIR\native-picker.js"
  Delete "$INSTDIR\Set-Shortcut-Icon.cmd"
  Delete "$INSTDIR\chrome-profile.json"
  Delete "$INSTDIR\icon-bridge-token.txt"
  Delete "$INSTDIR\Apply-Icon-Direct.ps1"
  Delete "$INSTDIR\IconBridge-v1.exe"
  Delete "$INSTDIR\IconBridge-v2.exe"
  Delete "$INSTDIR\AfterdarkShellIdentity.cs"
  Delete "$INSTDIR\SpotifyIconTargets.ps1"
  Delete "$INSTDIR\spotify-taskbar-id.txt"
  Delete "$INSTDIR\spotify-shortcut-count.txt"
  Delete "$INSTDIR\shortcut-icon.txt"
  Delete "$INSTDIR\icon-index.json"
  Delete "$INSTDIR\AutoUpdate.ps1"
  Delete "$INSTDIR\Manage-Updates.ps1"
  Delete "$INSTDIR\Manage-Updates.cmd"
  Delete "$INSTDIR\last-update-check.txt"
  ; Preserve auto-update-disabled.txt as a user preference for reinstall.
  RMDir /r "$INSTDIR\update-cache"
  Delete "$INSTDIR\Check-For-Updates.cmd"
  Delete "$INSTDIR\Disable-Auto-Updates.cmd"
  Delete "$INSTDIR\Enable-Auto-Updates.cmd"
  Delete "$INSTDIR\UpdateCore.ps1"
  Delete "$INSTDIR\UpdateTask.ps1"
  Delete "$INSTDIR\README.txt"
  Delete "$INSTDIR\TEST-REPORT.txt"
  Delete "$INSTDIR\edition.txt"
  Delete "$INSTDIR\release-version.txt"
  Delete "$INSTDIR\update-config.json"
  Delete "$INSTDIR\NativeThemeCore.ps1"
  Delete "$INSTDIR\Native-Themes.ps1"
  Delete "$INSTDIR\Launch-Native.ps1"
  Delete "$INSTDIR\native-user.css"
  Delete "$INSTDIR\native-theme-applied.json"
  Delete "$INSTDIR\native-setup-consent.txt"
  ; Keep native-theme-settings.json and native-wallpaper.jpg for reinstall; never touch Spotify/Spicetify files.
  Delete "$INSTDIR\SpotifyReplacement.ps1"
  Delete "$INSTDIR\Replace-Spotify.ps1"
  Delete "$INSTDIR\Replace-Spotify.cmd"
  Delete "$INSTDIR\Setup.ps1"
  Delete "$INSTDIR\Remove-Setup.ps1"
  Delete "$INSTDIR\installed-version.txt"
  Delete "$INSTDIR\update.log"
  Delete "$INSTDIR\Uninstall-Afterdark.exe"
  RMDir "$INSTDIR"
SectionEnd

