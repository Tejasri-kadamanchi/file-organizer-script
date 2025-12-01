# File Organizer - PowerShell Task Scheduler Helper
# Run this script as Administrator to set up automatic file organization

param(
    [string]$Action = "menu",
    [string]$TargetFolder = "$env:USERPROFILE\Downloads",
    [string]$TaskName = "FileOrganizer-AutoCleanup"
)

# Script configuration
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$scriptPath = Join-Path $scriptRoot "file_organizer.py"
$configPath = Join-Path $scriptRoot "config.json"

function Test-Admin {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Show-Menu {
    Clear-Host
    Write-Host "============================================" -ForegroundColor Cyan
    Write-Host "File Organizer - Task Scheduler Setup" -ForegroundColor Cyan
    Write-Host "============================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Configuration:" -ForegroundColor Yellow
    Write-Host "  Script: $scriptPath"
    Write-Host "  Target: $TargetFolder"
    Write-Host "  Config: $configPath"
    Write-Host "  Task Name: $TaskName"
    Write-Host ""
    Write-Host "Choose an option:" -ForegroundColor Yellow
    Write-Host "1. Create daily task (11 PM)"
    Write-Host "2. Create weekly task (Sunday 11 PM)"
    Write-Host "3. Create task with custom schedule"
    Write-Host "4. List scheduled tasks"
    Write-Host "5. View task details"
    Write-Host "6. Delete scheduled task"
    Write-Host "7. Disable scheduled task"
    Write-Host "8. Enable scheduled task"
    Write-Host "9. Run dry-run"
    Write-Host "10. Run actual organization"
    Write-Host "11. Exit"
    Write-Host ""
}

function Create-DailyTask {
    Write-Host "Creating daily task at 11 PM..." -ForegroundColor Green
    
    $action = New-ScheduledTaskAction -Execute "python.exe" `
        -Argument "`"$scriptPath`" -p `"$TargetFolder`" -c `"$configPath`""
    
    $trigger = New-ScheduledTaskTrigger -Daily -At 23:00
    
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType ServiceAccount -RunLevel Highest
    
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    
    try {
        Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force -ErrorAction Stop
        Write-Host "✓ Daily task created successfully!" -ForegroundColor Green
    }
    catch {
        Write-Host "✗ Error creating task: $_" -ForegroundColor Red
    }
}

function Create-WeeklyTask {
    Write-Host "Creating weekly task (Sunday at 11 PM)..." -ForegroundColor Green
    
    $action = New-ScheduledTaskAction -Execute "python.exe" `
        -Argument "`"$scriptPath`" -p `"$TargetFolder`" -c `"$configPath`""
    
    $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 23:00
    
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType ServiceAccount -RunLevel Highest
    
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    
    try {
        Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force -ErrorAction Stop
        Write-Host "✓ Weekly task created successfully!" -ForegroundColor Green
    }
    catch {
        Write-Host "✗ Error creating task: $_" -ForegroundColor Red
    }
}

function Create-CustomTask {
    Write-Host ""
    Write-Host "Custom Schedule Setup" -ForegroundColor Yellow
    
    $frequency = Read-Host "Frequency (Daily/Weekly/Monthly)"
    $hour = Read-Host "Hour (0-23)"
    $minute = Read-Host "Minute (0-59)"
    
    $timeSpan = New-TimeSpan -Hours $hour -Minutes $minute
    
    $action = New-ScheduledTaskAction -Execute "python.exe" `
        -Argument "`"$scriptPath`" -p `"$TargetFolder`" -c `"$configPath`""
    
    $principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType ServiceAccount -RunLevel Highest
    
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    
    if ($frequency -eq "Weekly") {
        $day = Read-Host "Day (Monday/Tuesday/Wednesday/Thursday/Friday/Saturday/Sunday)"
        $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $day -At $timeSpan
    }
    elseif ($frequency -eq "Monthly") {
        $dayOfMonth = Read-Host "Day of month (1-31)"
        $trigger = New-ScheduledTaskTrigger -Monthly -DayOfMonth $dayOfMonth -At $timeSpan
    }
    else {
        $trigger = New-ScheduledTaskTrigger -Daily -At $timeSpan
    }
    
    try {
        Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force -ErrorAction Stop
        Write-Host "✓ Custom task created successfully!" -ForegroundColor Green
    }
    catch {
        Write-Host "✗ Error creating task: $_" -ForegroundColor Red
    }
}

function List-Tasks {
    Write-Host ""
    Write-Host "Scheduled Tasks:" -ForegroundColor Yellow
    Get-ScheduledTask -TaskName "*$TaskName*" -ErrorAction SilentlyContinue | 
        Format-Table -Property TaskName, State, @{Name="Last Run";Expression={$_.LastRunTime}}, @{Name="Next Run";Expression={$_.NextRunTime}} -AutoSize
}

function View-TaskDetails {
    Write-Host ""
    Write-Host "Task Details:" -ForegroundColor Yellow
    $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    if ($task) {
        $task | Format-List -Property TaskName, State, Date, Author, Description
        Write-Host ""
        Write-Host "Actions:" -ForegroundColor Yellow
        $task.Actions | Format-List -Property Execute, Arguments
    }
    else {
        Write-Host "Task not found: $TaskName" -ForegroundColor Red
    }
}

function Delete-Task {
    Write-Host ""
    $confirm = Read-Host "Are you sure you want to delete the task '$TaskName'? (yes/no)"
    if ($confirm -eq "yes") {
        try {
            Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction Stop
            Write-Host "✓ Task deleted successfully!" -ForegroundColor Green
        }
        catch {
            Write-Host "✗ Error deleting task: $_" -ForegroundColor Red
        }
    }
    else {
        Write-Host "Cancelled." -ForegroundColor Yellow
    }
}

function Disable-Task {
    Write-Host ""
    try {
        Disable-ScheduledTask -TaskName $TaskName -ErrorAction Stop
        Write-Host "✓ Task disabled successfully!" -ForegroundColor Green
    }
    catch {
        Write-Host "✗ Error disabling task: $_" -ForegroundColor Red
    }
}

function Enable-Task {
    Write-Host ""
    try {
        Enable-ScheduledTask -TaskName $TaskName -ErrorAction Stop
        Write-Host "✓ Task enabled successfully!" -ForegroundColor Green
    }
    catch {
        Write-Host "✗ Error enabling task: $_" -ForegroundColor Red
    }
}

function Run-DryRun {
    Write-Host ""
    Write-Host "Running dry-run simulation..." -ForegroundColor Green
    Write-Host ""
    & python.exe "$scriptPath" -p "$TargetFolder" -c "$configPath" --dry-run
}

function Run-Actual {
    Write-Host ""
    Write-Host "WARNING: This will actually move files!" -ForegroundColor Yellow
    $confirm = Read-Host "Type 'yes' to proceed"
    if ($confirm -eq "yes") {
        Write-Host "Running file organizer..." -ForegroundColor Green
        Write-Host ""
        & python.exe "$scriptPath" -p "$TargetFolder" -c "$configPath"
    }
    else {
        Write-Host "Cancelled." -ForegroundColor Yellow
    }
}

# Main loop
if (-not (Test-Admin)) {
    Write-Host "This script requires Administrator privileges!" -ForegroundColor Red
    Write-Host "Please run PowerShell as Administrator." -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $scriptPath)) {
    Write-Host "Error: Script not found at $scriptPath" -ForegroundColor Red
    exit 1
}

while ($true) {
    Show-Menu
    $choice = Read-Host "Enter choice (1-11)"
    
    switch ($choice) {
        "1" { Create-DailyTask }
        "2" { Create-WeeklyTask }
        "3" { Create-CustomTask }
        "4" { List-Tasks }
        "5" { View-TaskDetails }
        "6" { Delete-Task }
        "7" { Disable-Task }
        "8" { Enable-Task }
        "9" { Run-DryRun }
        "10" { Run-Actual }
        "11" { exit 0 }
        default { Write-Host "Invalid choice. Please try again." -ForegroundColor Red }
    }
    
    Write-Host ""
    Write-Host "Press any key to continue..." -ForegroundColor Gray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}
