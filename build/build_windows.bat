@echo off
REM Crea un pacchetto Windows autocontenuto per Ren'Py WTForge (.zip)
REM Va eseguito su una macchina Windows con l'ambiente ".venv" gia' creato
REM (es. tramite `uv sync` o avviando start.bat almeno una volta).
setlocal enabledelayedexpansion

set "SCRIPT_DIR=%~dp0"
set "PROJECT_DIR=%SCRIPT_DIR%.."
cd /d "%PROJECT_DIR%"

if not exist ".venv" (
    echo [WTForge Windows] ERROR: .venv non trovato. Esegui prima start.bat ^(o 'uv sync'^) per crearlo.
    pause
    exit /b 1
)

set "APP_NAME=RenPy-WTForge"

REM Estrae la versione da pyproject.toml
for /f "delims=" %%i in ('powershell -NoProfile -Command "(Select-String -Path pyproject.toml -Pattern '^version\s*=\s*\"([^\"]+)\"').Matches[0].Groups[1].Value"') do set "VERSION=%%i"
if "%VERSION%"=="" set "VERSION=0.0.0"

set "ARCH=%PROCESSOR_ARCHITECTURE%"
set "BUNDLE_NAME=%APP_NAME%-v%VERSION%-windows-%ARCH%"
set "BUNDLE_DIR=dist\%BUNDLE_NAME%"

echo [WTForge Windows] Building %BUNDLE_NAME%...

if exist "%BUNDLE_DIR%" rmdir /s /q "%BUNDLE_DIR%"
mkdir "%BUNDLE_DIR%"

echo [WTForge Windows] Copying project into bundle...
xcopy /E /I /Q /Y ".venv" "%BUNDLE_DIR%\.venv" >nul
copy /Y wt_tool.py "%BUNDLE_DIR%\" >nul
copy /Y wt_analyzer.py "%BUNDLE_DIR%\" >nul
copy /Y wt_generator.py "%BUNDLE_DIR%\" >nul
copy /Y wt_extractor.py "%BUNDLE_DIR%\" >nul
copy /Y wt_effects.py "%BUNDLE_DIR%\" >nul
copy /Y wt_gallery.py "%BUNDLE_DIR%\" >nul
copy /Y start.sh "%BUNDLE_DIR%\" >nul
copy /Y start.bat "%BUNDLE_DIR%\" >nul
copy /Y pyproject.toml "%BUNDLE_DIR%\" >nul
copy /Y README.md "%BUNDLE_DIR%\" >nul
copy /Y README_it.md "%BUNDLE_DIR%\" >nul
xcopy /E /I /Q /Y img "%BUNDLE_DIR%\img" >nul
xcopy /E /I /Q /Y "UnRen Tools" "%BUNDLE_DIR%\UnRen Tools" >nul
mkdir "%BUNDLE_DIR%\config"

REM Script di lancio autocontenuto (usa il python gia' presente in .venv,
REM senza richiedere uv sulla macchina di destinazione)
set "LAUNCHER=%BUNDLE_DIR%\RenPy-WTForge.bat"
(
    echo @echo off
    echo REM Launcher autocontenuto per RenPy-WTForge ^(Windows^)
    echo cd /d "%%~dp0"
    echo set "PYTHON=%%~dp0.venv\Scripts\python.exe"
    echo if not exist "%%PYTHON%%" ^(
    echo     echo [WTForge] ERRORE: virtualenv non trovato in %%~dp0.venv
    echo     pause
    echo     exit /b 1
    echo ^)
    echo set "PYTHONPATH=%%~dp0"
    echo "%%PYTHON%%" wt_tool.py
) > "%LAUNCHER%"

echo [WTForge Windows] Bundle ready: %BUNDLE_DIR%

REM Crea archivio zip per la distribuzione
set "ZIP_NAME=%BUNDLE_NAME%.zip"
set "ZIP_PATH=dist\%ZIP_NAME%"

echo [WTForge Windows] Creating archive: %ZIP_PATH%
if exist "%ZIP_PATH%" del /f /q "%ZIP_PATH%"
powershell -NoProfile -Command "Compress-Archive -Path '%BUNDLE_DIR%' -DestinationPath '%ZIP_PATH%' -Force"
echo [WTForge Windows] Archive ready: %ZIP_PATH%

endlocal
