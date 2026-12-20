Unicode true
ManifestDPIAware true
ManifestSupportedOS all
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32
!include "MUI2.nsh"
!include "x64.nsh"
!include "WinVer.nsh"
!include "FileFunc.nsh"
!define APP "GlucoPulse Link"
!define VER "1.7.0"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\GlucoPulseLink"
!define RUNKEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define HOME "$LOCALAPPDATA\Programs\GlucoPulse Link"
!define MUI_ICON "Pulse.ico"
!define MUI_UNICON "Pulse.ico"
Name "${APP}"
OutFile "${OUTPUT}"
InstallDir "${HOME}"
VIProductVersion "1.7.0.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "FileDescription" "${APP} Setup"
VIAddVersionKey "FileVersion" "${VER}"
VIAddVersionKey "ProductVersion" "${VER}"
VIAddVersionKey "LegalCopyright" "GlucoPulse Link contributors"

!ifdef SIGNER
  !uninstfinalize 'sh "${SIGNER}" "%1"' = 0
  !finalize 'sh "${SIGNER}" "%1"' = 0
!endif

!define MUI_WELCOMEPAGE_TEXT "$(Welcome)"
!define MUI_WELCOMEPAGE_TITLE "${APP} ${VER}"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW InstallButton
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\GlucoPulse.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Russian"

LangString InstallNow ${LANG_ENGLISH} "Install"
LangString InstallNow ${LANG_RUSSIAN} "Установить"
LangString Welcome ${LANG_ENGLISH} "Close GlucoPulse Link before updating.$\r$\n$\r$\nSetup includes .NET and the Tailscale component. Shortcuts will appear on your desktop and Start menu.$\r$\n$\r$\nAfter installation, sign in with the same account as on your phone."
LangString Welcome ${LANG_RUSSIAN} "Перед обновлением закройте GlucoPulse Link.$\r$\n$\r$\nВ комплект входят .NET и модуль Tailscale. Ярлыки появятся на рабочем столе и в меню «Пуск».$\r$\n$\r$\nПосле установки войдите в тот же аккаунт, что и на телефоне."
LangString Unsupported ${LANG_ENGLISH} "Windows 10 or later (x64) is required."
LangString Unsupported ${LANG_RUSSIAN} "Нужна Windows 10 или новее (x64)."
LangString Locked ${LANG_ENGLISH} "Close GlucoPulse Link using Exit in the tray, then retry. Check folder permissions if the problem persists."
LangString Locked ${LANG_RUSSIAN} "Выберите «Выход» в меню значка GlucoPulse у часов и повторите попытку. Если ошибка повторится, проверьте доступ к папке."

Function InstallButton
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${WM_SETTEXT} 0 "STR:$(InstallNow)"
FunctionEnd

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_ICONSTOP|MB_OK "$(Unsupported)" /SD IDOK
    Abort
  ${EndIf}
  StrCpy $INSTDIR "${HOME}"
FunctionEnd

Section
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  SetOverwrite on
  Delete "$INSTDIR\GlucoPulse.new"
  IfFileExists "$INSTDIR\GlucoPulse.new" failed
  ClearErrors
  File /oname=GlucoPulse.new "${STAGE}/app/GlucoPulse.exe"
  IfErrors failed
  IfFileExists "$INSTDIR\GlucoPulse.new" 0 failed
  replace:
    ClearErrors
    StrCpy $1 "$INSTDIR\GlucoPulse.new"
    StrCpy $2 "$INSTDIR\GlucoPulse.exe"
    System::Call 'kernel32::MoveFileExW(w r1, w r2, i 9) i.r0'
    StrCmp $0 0 busy
    ClearErrors
    File "${STAGE}/DOTNET-NOTICES.txt"
    WriteUninstaller "$INSTDIR\Uninstall.exe"
    IfErrors failed
    CreateShortcut "$SMPROGRAMS\${APP}.lnk" "$INSTDIR\GlucoPulse.exe"
    CreateShortcut "$DESKTOP\${APP}.lnk" "$INSTDIR\GlucoPulse.exe"
    ReadRegStr $0 HKCU "${RUNKEY}" "${APP}"
    ${If} $0 != ""
      WriteRegStr HKCU "${RUNKEY}" "${APP}" '"$INSTDIR\GlucoPulse.exe"'
    ${EndIf}
    WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APP}"
    WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VER}"
    WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\GlucoPulse.exe"
    WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
    WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
    WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
    ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
    WriteRegDWORD HKCU "${UNKEY}" "EstimatedSize" $0
    Goto done
  busy:
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "$(Locked)" /SD IDCANCEL IDRETRY replace
  failed:
    Delete "$INSTDIR\GlucoPulse.new"
    Abort
  done:
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  StrCmp $INSTDIR "${HOME}" +2
    Abort
  retry:
    ClearErrors
    Delete "$INSTDIR\GlucoPulse.exe"
    IfErrors 0 cleanup
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "$(Locked)" /SD IDCANCEL IDRETRY retry
    Abort
  cleanup:
    ReadRegStr $0 HKCU "${RUNKEY}" "${APP}"
    ${If} $0 == '"$INSTDIR\GlucoPulse.exe"'
      DeleteRegValue HKCU "${RUNKEY}" "${APP}"
    ${EndIf}
    Delete "$SMPROGRAMS\${APP}.lnk"
    Delete "$DESKTOP\${APP}.lnk"
    DeleteRegKey HKCU "${UNKEY}"
    Delete "$INSTDIR\DOTNET-NOTICES.txt"
    Delete "$INSTDIR\Uninstall.exe"
    RMDir "$INSTDIR"
SectionEnd
