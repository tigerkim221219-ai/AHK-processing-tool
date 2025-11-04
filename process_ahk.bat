@echo off
chcp 65001 >nul 2>&1
setlocal enabledelayedexpansion

set "BATCH_DIR=%~dp0"
set "PS_SCRIPT=%BATCH_DIR%process_ahk.ps1"
set "INTERACTIVE_SCRIPT=%BATCH_DIR%process_ahk_interactive.ps1"

if not "%~1"=="" (
    set "FILE_ARGS="
    :BUILD_LIST
    if not "%~1"=="" (
        set "FILE_ARGS=!FILE_ARGS! "%~1""
        shift
        goto BUILD_LIST
    )
    
    powershell.exe -ExecutionPolicy Bypass -NoProfile -File "%PS_SCRIPT%" !FILE_ARGS!
    
    echo.
    echo ========================================
    echo 紐⑤뱺 ?뚯씪 泥섎━ ?꾨즺
    echo ========================================
    echo.
    echo ?ㅼ쓬 ?뚯씪??泥섎━?섎젮硫?
    echo   - ??諛곗튂 ?뚯씪??AHK ?뚯씪???ㅼ떆 ?쒕옒洹????쒕∼?섏꽭??
    echo   - ?먮뒗 Ctrl+C瑜??뚮윭 醫낅즺?섏꽭??
    echo.
    pause
    exit /b 0
)

echo ========================================
echo AHK ?뚯씪 ?먮룞 泥섎━ ?꾧뎄
echo ========================================
echo.
echo ?ъ슜 諛⑸쾿:
echo   1. ??諛곗튂 ?뚯씪??AHK ?뚯씪???쒕옒洹????쒕∼?섏꽭??
echo   2. ?먮뒗 ?꾨옒 PowerShell 李쎌뿉???뚯씪 寃쎈줈瑜??낅젰?섏꽭??
echo   3. ?щ윭 ?뚯씪???곗냽?쇰줈 泥섎━?????덉뒿?덈떎
echo   4. 醫낅즺?섎젮硫?鍮?以꾩뿉??Enter瑜??꾨Ⅴ?몄슂
echo.
echo ========================================
echo.

if exist "%INTERACTIVE_SCRIPT%" (
    powershell.exe -ExecutionPolicy Bypass -NoProfile -File "%INTERACTIVE_SCRIPT%"
) else (
    echo [?ㅻ쪟] ??뷀삎 ?ㅽ겕由쏀듃瑜?李얠쓣 ???놁뒿?덈떎: %INTERACTIVE_SCRIPT%
    pause
    exit /b 1
)

echo.
echo 醫낅즺?섏뿀?듬땲??
pause