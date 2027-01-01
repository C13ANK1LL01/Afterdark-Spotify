Unicode true
!include "MUI2.nsh"
!include "LogicLib.nsh"
Name "Afterdark Spotify Native"
OutFile "dist/Afterdark-Spotify-${VERSION}-Setup.exe"
InstallDir "$LOCALAPPDATA\Afterdark\SpotifyNative"
RequestExecutionLevel user
SetCompressor /SOLID lzma
ShowInstDetails show
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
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
  SetOutPath "$INSTDIR"
  File /r "dist/native-package/*"
  StrCpy $1 ""
  IfSilent 0 +2
  StrCpy $1 "-AutoUpdate"
  ExecWait '"$WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$INSTDIR\Setup.ps1" $1' $0
  ${If} $0 != 0
    SetErrorLevel 1
    Abort
  ${EndIf}
  WriteUninstaller "$INSTDIR\Uninstall-Afterdark.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "DisplayName" "Afterdark Spotify Native"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "UninstallString" '"$INSTDIR\Uninstall-Afterdark.exe"'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "Publisher" "Afterdark"
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative" "NoRepair" 1
  IfFileExists "$DESKTOP\Afterdark Spotify Native.lnk" +2 0
  CreateShortCut "$DESKTOP\Afterdark Spotify Native.lnk" "$INSTDIR\app\AfterdarkSpotifyNative.exe" "" "$INSTDIR\app\icons\221.ico" 0
  CreateDirectory "$SMPROGRAMS\Afterdark"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify Native.lnk" "$INSTDIR\app\AfterdarkSpotifyNative.exe"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Check for Updates.lnk" "$INSTDIR\Check-For-Updates.cmd"
  CreateShortCut "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Readme.lnk" "$INSTDIR\README.txt"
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
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify Native.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Check for Updates.lnk"
  Delete "$SMPROGRAMS\Afterdark\Afterdark Spotify Native - Readme.lnk"
  RMDir "$SMPROGRAMS\Afterdark"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\SpotifyNative"
  RMDir /r "$INSTDIR\app"
  Delete "$INSTDIR\AutoUpdate.ps1"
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
  Delete "$INSTDIR\Setup.ps1"
  Delete "$INSTDIR\Remove-Setup.ps1"
  Delete "$INSTDIR\installed-version.txt"
  Delete "$INSTDIR\update.log"
  Delete "$INSTDIR\Uninstall-Afterdark.exe"
  RMDir "$INSTDIR"
SectionEnd
