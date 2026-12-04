@echo off
rem at, atq and atrm: a job far in the future is registered, listed, printed and removed; the time parser refuses
rem what it cannot read and what has passed. Job numbers depend on the jobs that exist, so they are not printed.
setlocal
set "D=%TEMP%\banix at (t) & x %RANDOM%"
md "%D%"
cd /d "%D%"
echo echo from at>cmds.txt
set "N="
for /f "tokens=2" %%N in ('call "%BIN%\at" -q z -f cmds.txt 21:30 2099-12-31 2^>^&1') do set "N=%%N"
if defined N (echo ok at registers a job) else (echo FAIL at)
for /f "tokens=2,3,4" %%A in ('call "%BIN%\atq" -q z ^| findstr /b "%N%	"') do echo atq: %%A %%B %%C
call "%BIN%\at" -c %N%
schtasks /Query /TN "\banix-at\job-%N%" >NUL 2>&1 && echo ok the task exists
call "%BIN%\atrm" %N%
echo atrm: %errorlevel%
schtasks /Query /TN "\banix-at\job-%N%" >NUL 2>&1 || echo ok the task is gone
call "%BIN%\atq" -q z
call "%BIN%\atrm" %N% 2>NUL
echo atrm again: %errorlevel%
for /f "tokens=2,4,5" %%A in ('call "%BIN%\at" -q z 9pm 01.02.2099 ^<cmds.txt 2^>^&1') do set "N=%%A"&echo at 9pm 01.02.2099: %%B %%C
call "%BIN%\atrm" %N%
call "%BIN%\at" 10:00 2001-01-01 <cmds.txt 2>&1
echo at in the past: %errorlevel%
call "%BIN%\at" 25:00 <cmds.txt 2>&1
echo at 25:00: %errorlevel%
call "%BIN%\at" soon <cmds.txt 2>&1
echo at soon: %errorlevel%
call "%BIN%\at" -f nosuch.txt 23:00 2099-01-01 2>&1
echo at -f nosuch.txt: %errorlevel%
call "%BIN%\at" --version
cd /d "%TEMP%"
rd /s /q "%D%"
