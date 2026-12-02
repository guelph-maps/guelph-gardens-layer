$taskName   = "kk-GuelphGardensLayer"
$projectDir = $PSScriptRoot
$logFile    = "$projectDir\logs\scheduler.log"

if (-not (Test-Path "$projectDir\logs")) {
    New-Item -ItemType Directory -Path "$projectDir\logs" | Out-Null
}

$action = New-ScheduledTaskAction `
    -Execute "cmd.exe" `
    -Argument "/c `"`"$projectDir\run-scheduled.cmd`" >> `"$logFile`" 2>&1`""

# Weekly is enough: the roster gains a garden or two a year, and the footprints
# have not changed since 2025-06. The gap page is what moves week to week -- it
# diffs against live OSM.
# Weekly layers hold one of two bands, so no two drive tippecanoe in the same WSL
# instance at once: 16:30 (one sibling a day, Monday to Sunday) and, since
# 2026-12-02, 10:00 -- Monday guelph-water, Tuesday guelph-gardens, Wednesday
# toronto-poster-columns, Thursday guelph-bike. The 10:00 band was 19:30 until
# then; it moved so the evenings stay quiet. Its retries (two, half an hour
# apart) end well before the 16:30 band, and toronto-parks (daily 08:15, about
# 15 min) is done before it starts.
# The live task's action is wrapped by task-beholder's taskrun.exe. Re-running
# this script drops the wrap (re-apply with task-beholder's wrap-tasks.ps1); to
# change only the time, use Set-ScheduledTask -Trigger.
$trigger  = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Tuesday -At "10:00"
# StartBoundary without an offset: -At alone pins today's UTC offset, and the
# task then runs an hour off its time for half the year.
$trigger.StartBoundary = (Get-Date "10:00").ToString("yyyy-MM-ddTHH:mm:ss")
# Retries live in run-scheduled.cmd, not here: 'update' exits 75 when it sees no
# usable link, and 70 when no Overpass mirror answered and the gap page fell back
# to cached OSM (published first). The wrapper tries either again up to twice, half
# an hour apart, and the 3-hour limit leaves room for that. RestartCount covers only
# a launch that fails; Task Scheduler never re-runs on an exit code.
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 3) -StartWhenAvailable `
    -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 30)

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Force

Write-Host "Scheduled '$taskName' to run weekly on Tuesday at 10:00."
Write-Host "Log: $logFile"
