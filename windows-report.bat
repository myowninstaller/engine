@echo off
rem Starts windows-report.ps1 as a task, so Windows Setup does not wait for it.
icacls "%SystemDrive%\windows-report.cfg" /inheritance:r /grant *S-1-5-18:F *S-1-5-32-544:F
schtasks /create /f /tn WindowsReport /ru SYSTEM /rl HIGHEST /sc ONSTART /tr "powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File %SystemDrive%\windows-report.ps1"
schtasks /run /tn WindowsReport
del "%~f0"
