Unicode true
ManifestDPIAware true
ManifestSupportedOS all
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 32
!include "MUI2.nsh"
!include "x64.nsh"
!include "WinVer.nsh"
!define APP "GlucoPulse Link"
!define VER "1.10.1-beta.1"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\GlucoPulseLink"
!define RUNKEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define HOME "$LOCALAPPDATA\Programs\GlucoPulse Link"
!define MUI_ICON "Pulse.ico"
!define MUI_UNICON "Pulse.ico"
Name "${APP}"
OutFile "${OUTPUT}"
InstallDir "${HOME}"
InstallDirRegKey HKCU "${UNKEY}" "InstallLocation"
VIProductVersion "1.10.1.1"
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
!insertmacro MUI_PAGE_WELCOME
!define MUI_DIRECTORYPAGE_TEXT_TOP "$(ChooseFolder)"
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE CheckDirectory
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\GlucoPulse.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Russian"

LangString ChooseFolder ${LANG_ENGLISH} "Keep the suggested folder or click Browse to choose another one. Use a folder you can write to. Setup will remember your choice for updates."
LangString ChooseFolder ${LANG_RUSSIAN} "Оставьте предложенную папку или нажмите «Обзор» и выберите другую. Понадобится доступ на запись. При обновлении установщик предложит ту же папку."
LangString NoAccess ${LANG_ENGLISH} "Cannot write to this folder. Choose a folder you can write to, or use the suggested location."
LangString NoAccess ${LANG_RUSSIAN} "Не удалось записать файл в эту папку. Выберите папку с доступом на запись или оставьте предложенный путь."
LangString FileConflict ${LANG_ENGLISH} "This folder already contains a file with the same name. Select a separate folder for GlucoPulse Link."
LangString FileConflict ${LANG_RUSSIAN} "В папке уже есть файл с таким же именем. Выберите отдельную папку для GlucoPulse Link."
LangString NewLocation ${LANG_ENGLISH} "Shortcuts will point to the new location. The previous copy will remain in $0. Continue?"
LangString NewLocation ${LANG_RUSSIAN} "Ярлыки будут открывать новую копию. Старая останется в папке $0. Продолжить?"
LangString Welcome ${LANG_ENGLISH} "Close GlucoPulse Link before updating.$\r$\n$\r$\nSetup includes .NET and the Tailscale component. Shortcuts will appear on your desktop and Start menu.$\r$\n$\r$\nAfter installation, sign in with the same account as on your phone."
LangString Welcome ${LANG_RUSSIAN} "Перед обновлением закройте GlucoPulse Link.$\r$\n$\r$\nВ комплект входят .NET и модуль Tailscale. Ярлыки появятся на рабочем столе и в меню «Пуск».$\r$\n$\r$\nПосле установки войдите в тот же аккаунт, что и на телефоне."
LangString Unsupported ${LANG_ENGLISH} "Windows 10 or later (x64) is required."
LangString Unsupported ${LANG_RUSSIAN} "Нужна Windows 10 или новее (x64)."
LangString Locked ${LANG_ENGLISH} "Close GlucoPulse Link using Exit in the tray, then retry. Check folder permissions if the problem persists."
LangString Locked ${LANG_RUSSIAN} "Выберите «Выход» в меню значка GlucoPulse у часов и повторите попытку. Если ошибка повторится, проверьте доступ к папке."

Function CheckDirectory
  ReadRegStr $0 HKCU "${UNKEY}" "InstallLocation"
  StrCmp $0 $INSTDIR writable
  ; Avoid overwriting an unrelated uninstaller or application in a shared folder.
  IfFileExists "$INSTDIR\Uninstall.exe" conflict
  IfFileExists "$INSTDIR\GlucoPulse.exe" conflict
  IfFileExists "$INSTDIR\GlucoPulse.new" conflict
  IfFileExists "$INSTDIR\DOTNET-NOTICES.txt" conflict
  StrCmp $0 "" writable
  IfFileExists "$0\GlucoPulse.exe" 0 writable
  MessageBox MB_YESNO|MB_ICONQUESTION "$(NewLocation)" /SD IDYES IDYES writable
  Abort
  conflict:
    MessageBox MB_ICONEXCLAMATION|MB_OK "$(FileConflict)" /SD IDOK
    Abort
  writable:
    ClearErrors
    CreateDirectory "$INSTDIR"
    IfErrors denied
    GetTempFileName $1 "$INSTDIR"
    IfErrors denied
    Delete "$1"
    IfErrors denied
    Return
  denied:
    MessageBox MB_ICONEXCLAMATION|MB_OK "$(NoAccess)" /SD IDOK
    Abort
FunctionEnd

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_ICONSTOP|MB_OK "$(Unsupported)" /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Section
  SetShellVarContext current
  ${If} ${Silent}
    Call CheckDirectory
  ${EndIf}
  ClearErrors
  SetOutPath "$INSTDIR"
  IfErrors 0 +2
    Abort
  SetOverwrite on
  Delete "$INSTDIR\GlucoPulse.new"
  IfFileExists "$INSTDIR\GlucoPulse.new" failed
  ClearErrors
  File /oname=GlucoPulse.new "${STAGE}/app/GlucoPulse.exe"
  IfErrors failed
  IfFileExists "$INSTDIR\GlucoPulse.new" 0 failed
  ClearErrors
  File "${STAGE}/DOTNET-NOTICES.txt"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  IfErrors failed
  replace:
    ClearErrors
    StrCpy $1 "$INSTDIR\GlucoPulse.new"
    StrCpy $2 "$INSTDIR\GlucoPulse.exe"
    System::Call 'kernel32::MoveFileExW(w r1, w r2, i 9) i.r0'
    StrCmp $0 0 busy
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
    ; Report the install section size without scanning a user-selected folder.
    SectionGetSize 0 $0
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
  ReadRegStr $0 HKCU "${UNKEY}" "InstallLocation"
  StrCmp $INSTDIR $0 +2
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
