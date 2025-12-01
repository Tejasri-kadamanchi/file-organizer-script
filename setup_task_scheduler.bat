@echo off
REM File Organizer - Task Scheduler Helper
REM Run this to schedule automatic file organization
REM Adjust paths and times as needed

SETLOCAL ENABLEDELAYEDEXPANSION

REM Configuration
SET SCRIPT_PATH=C:\Users\%USERNAME%\OneDrive\Documents\GitHub\file-organizer-script\file_organizer.py
SET TARGET_FOLDER=C:\Users\%USERNAME%\Downloads
SET CONFIG_FILE=C:\Users\%USERNAME%\OneDrive\Documents\GitHub\file-organizer-script\config.json
SET TASK_NAME=FileOrganizer-AutoCleanup

REM Check if script exists
IF NOT EXIST "%SCRIPT_PATH%" (
    echo Error: Script not found at %SCRIPT_PATH%
    pause
    exit /b 1
)

echo.
echo ============================================
echo File Organizer - Task Scheduler Setup
echo ============================================
echo.
echo This utility will help you schedule automatic file organization.
echo.
echo Configuration:
echo   Script: %SCRIPT_PATH%
echo   Target Folder: %TARGET_FOLDER%
echo   Config File: %CONFIG_FILE%
echo   Task Name: %TASK_NAME%
echo.

:menu
echo.
echo Choose an option:
echo 1. Create scheduled task (daily at 11 PM)
echo 2. Create scheduled task (weekly on Sunday at 11 PM)
echo 3. Create scheduled task (custom time)
echo 4. List existing tasks
echo 5. Delete scheduled task
echo 6. Run once (dry run)
echo 7. Run once (actual)
echo 8. Exit
echo.
set /p choice="Enter choice (1-8): "

if "%choice%"=="1" goto create_daily
if "%choice%"=="2" goto create_weekly
if "%choice%"=="3" goto create_custom
if "%choice%"=="4" goto list_tasks
if "%choice%"=="5" goto delete_task
if "%choice%"=="6" goto run_dryrun
if "%choice%"=="7" goto run_actual
if "%choice%"=="8" goto end
goto menu

:create_daily
echo Creating daily task at 11 PM...
schtasks /create /tn "%TASK_NAME%" /tr "python \"%SCRIPT_PATH%\" -p \"%TARGET_FOLDER%\" -c \"%CONFIG_FILE%\"" /sc daily /st 23:00 /f
if errorlevel 1 (
    echo Error creating task. Make sure to run this as Administrator.
    pause
) else (
    echo Task created successfully!
    echo View Task Scheduler to confirm and configure additional options.
)
pause
goto menu

:create_weekly
echo Creating weekly task (Sunday at 11 PM)...
schtasks /create /tn "%TASK_NAME%" /tr "python \"%SCRIPT_PATH%\" -p \"%TARGET_FOLDER%\" -c \"%CONFIG_FILE%\"" /sc weekly /d SUN /st 23:00 /f
if errorlevel 1 (
    echo Error creating task. Make sure to run this as Administrator.
    pause
) else (
    echo Task created successfully!
    echo View Task Scheduler to confirm and configure additional options.
)
pause
goto menu

:create_custom
echo Enter custom schedule details...
set /p hour="Enter hour (0-23): "
set /p minute="Enter minute (0-59): "
set /p frequency="Enter frequency (DAILY/WEEKLY/MONTHLY): "

if /i "%frequency%"=="WEEKLY" (
    set /p day="Enter day (MON,TUE,WED,THU,FRI,SAT,SUN): "
    schtasks /create /tn "%TASK_NAME%" /tr "python \"%SCRIPT_PATH%\" -p \"%TARGET_FOLDER%\" -c \"%CONFIG_FILE%\"" /sc %frequency% /d %day% /st %hour%:%minute% /f
) else (
    schtasks /create /tn "%TASK_NAME%" /tr "python \"%SCRIPT_PATH%\" -p \"%TARGET_FOLDER%\" -c \"%CONFIG_FILE%\"" /sc %frequency% /st %hour%:%minute% /f
)

if errorlevel 1 (
    echo Error creating task. Make sure to run this as Administrator.
    pause
) else (
    echo Task created successfully!
)
goto menu

:list_tasks
echo.
echo Listing all scheduled tasks containing "FileOrganizer":
schtasks /query /tn "%TASK_NAME%" /v
pause
goto menu

:delete_task
echo.
echo Are you sure you want to delete the task "%TASK_NAME%"?
set /p confirm="Type 'yes' to confirm: "
if /i "%confirm%"=="yes" (
    schtasks /delete /tn "%TASK_NAME%" /f
    echo Task deleted.
) else (
    echo Cancelled.
)
pause
goto menu

:run_dryrun
echo.
echo Running dry-run simulation...
python "%SCRIPT_PATH%" -p "%TARGET_FOLDER%" -c "%CONFIG_FILE%" --dry-run
pause
goto menu

:run_actual
echo.
echo WARNING: This will actually move files!
set /p confirm="Type 'yes' to proceed: "
if /i "%confirm%"=="yes" (
    python "%SCRIPT_PATH%" -p "%TARGET_FOLDER%" -c "%CONFIG_FILE%"
) else (
    echo Cancelled.
)
pause
goto menu

:end
echo.
echo Goodbye!
echo.
exit /b 0
