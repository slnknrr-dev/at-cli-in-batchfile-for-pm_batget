@rem at([-f FILE] [-q Q] [-m] [-l] [-r N...] [-c N] TIMESPEC...): N in env:ERRORLEVEL
@rem   scheduleCommandsOnceThroughTheTaskScheduler(timespec)
@rem   One body for at, atq and atrm: the name of the command picks the mode.
:at
@set ".argp.code=1"
@for %%V in (file queue qset mode isnow) do @set ".at.%%V="
@set ".at.queue=a"
  @if /i "%~n0" == "atq" (@set ".at.mode=list")
  @if /i "%~n0" == "atrm" (@set ".at.mode=remove")
@goto .argp.parse

@rem arg: -f FILE: read the commands from FILE
:arg[-f]
@set ".argp.ret=at.file"&@goto .argp.take
  :at.file
  @if defined .argp.end (@goto .argp.need)
@set ".at.file=%.argp.w%"&@goto .argp.next

@rem arg: -q QUEUE
:arg[-q]
@set ".argp.ret=at.queue"&@goto .argp.take
  :at.queue
  @if defined .argp.end (@goto .argp.need)
@set ".at.queue=%.argp.w:~0,1%"&@set ".at.qset=1"&@goto .argp.next

@rem arg: -m -M -v: no mail on Windows; the output goes to at.log
:arg[-m][-M][-v]
@goto .argp.next

@rem arg: -l: as atq
:arg[-l]
@set ".at.mode=list"&@goto .argp.next

@rem arg: -r -d: as atrm
:arg[-r][-d]
@set ".at.mode=remove"&@goto .argp.next

@rem arg: -c: print the jobs
:arg[-c]
@set ".at.mode=cat"&@goto .argp.next

@rem arg: --help
:arg[--help][-h]
@echo Usage: at [-f FILE] [-q QUEUE] TIME [DATE] [+ N UNIT]
@echo        at -c JOB...      atq [-q QUEUE]      atrm JOB...
@echo Run commands once, at TIME, through the Task Scheduler. The commands are read
@echo from standard input (end with Ctrl+Z, Enter) or from FILE, and run by cmd.exe
@echo as you, without a window, in the folder at was called from.
@echo(
@echo TIME is HH:MM, HHMM, H am/pm, now, noon, midnight or teatime; DATE is today,
@echo tomorrow, YYYY-MM-DD, MM/DD/YY[YY] or DD.MM.YY[YY]; then + N minutes, hours,
@echo days or weeks. A TIME that has passed today means tomorrow.
@echo(
@echo Jobs are tasks in the folder \banix-at\ of the Task Scheduler; their files and
@echo at.log with what they printed are in %%APPDATA%%\banix\at.
@call :.at.clean&@goto .argp.stop

@rem arg: --version
:arg[--version][-V]
@echo %~n0 (banix at) 0.1.0
@call :.at.clean&@goto .argp.stop

@rem main(): N in env:ERRORLEVEL
@rem   scheduleListRemoveOrPrint()
:main
@set ".at.rc=0"&@set ".at.dir=%APPDATA%\banix\at"
  @if NOT exist "%.at.dir%\" (@md "%.at.dir%" >NUL 2>NUL)
  @if "%.at.mode%" == "list" (@call :.at.list&@goto main.end)
  @if "%.at.mode%" == "remove" (@call :.at.each .at.remove&@goto main.end)
  @if "%.at.mode%" == "cat" (@call :.at.each .at.cat&@goto main.end)
  @if "%argc%" == "0" (@echo(Garbled time>&2&@set ".at.rc=1"&@goto main.end)
@call :.at.when
  @if defined .at.bad (@echo(%.at.bad%>&2&@set ".at.rc=1"&@goto main.end)
@call :.at.submit
@goto main.end
  :main.end
@set "ERRORLEVEL=%.at.rc%"
@call :.at.clean&@goto .std.err.out

@rem at.when(): S in env:.at.jdn .at.min .at.bad
@rem   dayAndMinuteOfTheTimespec(argv)
:.at.when
@set ".at.bad="&@set ".at.i=0"&@set ".at.w= "
  :.at.when.join
@set /a ".at.i+=1"
  @if %.at.i% GTR %argc% (@goto .at.when.parse)
@for /f "tokens=1* delims==" %%A in ('@set argv[%.at.i%]') do @if "%%A" == "argv[%.at.i%]" @set ".at.w=%.at.w%%%B "
@goto .at.when.join
  :.at.when.parse
@call "%~dp0..\..\.balib\dt\dt.cmd" :.dt.now
@set ".at.jdn=%.dt.n%"&@set /a ".at.nowmin=%.dt.s%/60"
@set ".at.w=%.at.w:+= + %"
@set ".at.w=%.at.w:am= am%"&@set ".at.w=%.at.w:pm= pm%"
@set ".at.min="&@set ".at.day="&@set ".at.off=0"&@set ".at.unit="&@set ".at.ampm="&@set ".at.plus="
@for %%T in (%.at.w%) do @call :.at.word "%%~T"
  @if defined .at.bad (@goto :eof)
  @if NOT defined .at.min (@set ".at.bad=Garbled time"&@goto :eof)
  @if defined .at.plus @if NOT defined .at.unit (@set ".at.bad=Garbled time"&@goto :eof)
  @if "%.at.ampm%" == "pm" @if %.at.min% LSS 720 (@set /a ".at.min+=720")
  @if "%.at.ampm%" == "am" @if %.at.min% GEQ 720 (@set /a ".at.min-=720")
  @if NOT defined .at.day (@set ".at.day=%.at.jdn%"&@if %.at.min% LEQ %.at.nowmin% @if NOT defined .at.isnow @set /a ".at.day=%.at.jdn%+1")
  @if defined .at.unit (@call :.at.add)
@set /a ".at.min+=0"
  @if %.at.day% LSS %.at.jdn% (@set ".at.bad=Can't schedule a job in the past"&@goto :eof)
  @if %.at.day% EQU %.at.jdn% @if %.at.min% LSS %.at.nowmin% (@set ".at.bad=Can't schedule a job in the past"&@goto :eof)
@goto :eof

@rem at.word(word): void in env:.at.min .at.day .at.off .at.unit .at.bad
@rem   readOneWordOfTheTimespec(word)
:.at.word
@set ".at.t=%~1"
  @if defined .at.bad (@goto :eof)
  @if /i "%.at.t%" == "now" (@set ".at.min=%.at.nowmin%"&@set ".at.isnow=1"&@goto :eof)
  @if /i "%.at.t%" == "noon" (@set ".at.min=720"&@goto :eof)
  @if /i "%.at.t%" == "midnight" (@set ".at.min=0"&@goto :eof)
  @if /i "%.at.t%" == "teatime" (@set ".at.min=960"&@goto :eof)
  @if /i "%.at.t%" == "am" (@set ".at.ampm=am"&@goto :eof)
  @if /i "%.at.t%" == "pm" (@set ".at.ampm=pm"&@goto :eof)
  @if /i "%.at.t%" == "today" (@set ".at.day=%.at.jdn%"&@goto :eof)
  @if /i "%.at.t%" == "tomorrow" (@set /a ".at.day=%.at.jdn%+1"&@goto :eof)
  @if "%.at.t%" == "+" (@set ".at.plus=1"&@goto :eof)
@for %%U in (minute minutes min) do @if /i "%.at.t%" == "%%U" @set ".at.unit=1"
@for %%U in (hour hours) do @if /i "%.at.t%" == "%%U" @set ".at.unit=60"
@for %%U in (day days) do @if /i "%.at.t%" == "%%U" @set ".at.unit=1440"
@for %%U in (week weeks) do @if /i "%.at.t%" == "%%U" @set ".at.unit=10080"
  @if defined .at.unit (@goto :eof)
  @if defined .at.plus (@goto .at.word.n)
  @if NOT "%.at.t::=%" == "%.at.t%" (@goto .at.word.hm)
  @if NOT "%.at.t:-=%" == "%.at.t%" (@goto .at.word.iso)
  @if NOT "%.at.t:/=%" == "%.at.t%" (@goto .at.word.us)
  @if NOT "%.at.t:.=%" == "%.at.t%" (@goto .at.word.eu)
@set ".at.x="&@for /f "delims=0123456789" %%X in ("x%.at.t%") do @if NOT "%%X" == "x" @set ".at.x=1"
  @if defined .at.x (@set ".at.bad=Garbled time"&@goto :eof)
  @if "%.at.t:~2%" == "" (@set /a ".at.min=(1%.at.t%-100)*60"&@if "%.at.t:~1%" == "" @set /a ".at.min=%.at.t%*60")&@goto :eof
  @if "%.at.t:~4%" == "" (@set /a ".at.min=(1%.at.t:~0,-2%-100)*60+(1%.at.t:~-2%-100)"&@if "%.at.t:~3%" == "" @set /a ".at.min=%.at.t:~0,1%*60+(1%.at.t:~-2%-100)")&@goto :eof
@set ".at.bad=Garbled time"
@goto :eof
  :.at.word.n
@set ".at.x="&@for /f "delims=0123456789" %%X in ("x%.at.t%") do @if NOT "%%X" == "x" @set ".at.x=1"
  @if defined .at.x (@set ".at.bad=Garbled time"&@goto :eof)
@set /a ".at.off=%.at.t%"
@goto :eof
  :.at.word.hm
@set ".at.h="&@set ".at.m="
@for /f "tokens=1,2 delims=:" %%A in ("%.at.t%") do @set ".at.h=%%A"&@set ".at.m=%%B"
@call :.at.num h 23
@call :.at.num m 59
  @if defined .at.bad (@goto :eof)
@set /a ".at.min=%.at.h%*60+%.at.m%"
@goto :eof
  :.at.word.iso
@for /f "tokens=1-3 delims=-" %%A in ("%.at.t%") do @set ".at.y=%%A"&@set ".at.mo=%%B"&@set ".at.d=%%C"
@goto .at.word.date
  :.at.word.us
@for /f "tokens=1-3 delims=/" %%A in ("%.at.t%") do @set ".at.mo=%%A"&@set ".at.d=%%B"&@set ".at.y=%%C"
@goto .at.word.date
  :.at.word.eu
@for /f "tokens=1-3 delims=." %%A in ("%.at.t%") do @set ".at.d=%%A"&@set ".at.mo=%%B"&@set ".at.y=%%C"
  :.at.word.date
@call :.at.num mo 12
@call :.at.num d 31
@call :.at.num y 9999
  @if defined .at.bad (@goto :eof)
  @if %.at.y% LSS 100 (@set /a ".at.y+=2000")
@set ".at.mo=0%.at.mo%"&@set ".at.d=0%.at.d%"
@call "%~dp0..\..\.balib\dt\dt.cmd" :.dt.jdn "%.at.y%-%.at.mo:~-2%-%.at.d:~-2%"
@set ".at.day=%.dt.n%"
@goto :eof

@rem at.num(name, max): void in env:.at.<name> .at.bad
@rem   checkOneNumberOfTheTimespec(name, max)
:.at.num
@call set ".at.v=%%.at.%~1%%"
@set ".at.x="&@for /f "delims=0123456789" %%X in ("x%.at.v%") do @if NOT "%%X" == "x" @set ".at.x=1"
  @if NOT defined .at.v (@set ".at.x=1")
  @if defined .at.x (@set ".at.bad=Garbled time"&@goto :eof)
@for /f "tokens=* delims=0" %%N in ("%.at.v%") do @set ".at.v=%%N"
  @if NOT defined .at.v (@set ".at.v=0")
  @if %.at.v% GTR %~2 (@set ".at.bad=Garbled time"&@goto :eof)
@set ".at.%~1=%.at.v%"
@goto :eof

@rem at.add(): void in env:.at.day .at.min
@rem   addTheOffsetCarryingWholeDays(offsetIn.at.off, unitIn.at.unit)
:.at.add
@set /a ".at.add=%.at.off%*%.at.unit%"
@set /a ".at.day+=%.at.add%/1440"
@set /a ".at.min+=%.at.add%%%1440"
  @if %.at.min% GEQ 1440 (@set /a ".at.min-=1440"&@set /a ".at.day+=1")
@goto :eof

@rem at.submit(): void in env:.at.rc
@rem   writeTheJobAndCreateItsTask(dayIn.at.day, minuteIn.at.min)
:.at.submit
@call "%~dp0..\..\.balib\dt\dt.cmd" :.dt.civil %.at.day%
@set /a ".at.hh=100+%.at.min%/60"&@set /a ".at.mm=100+%.at.min%%%60"
@set ".at.hm=%.at.hh:~1%:%.at.mm:~1%"
@set ".at.when=%.dt.iso% %.at.hm%"
@set ".at.n=0"
  :.at.submit.n
@set /a ".at.n+=1"
  @if exist "%.at.dir%\%.at.n%.cmd" (@goto .at.submit.n)
@set ".at.job=%.at.dir%\%.at.n%.cmd"&@set ".at.body=%.at.dir%\%.at.n%.job.cmd"
  @if defined .at.file (@goto .at.submit.file)
@"%SystemRoot%\System32\findstr.exe" "^" >"%.at.body%"
@goto .at.submit.made
  :.at.submit.file
  @if NOT exist "%.at.file%" (@echo(Cannot open input file %.at.file%: No such file or directory>&2&@set ".at.rc=1"&@goto :eof)
@copy /y "%.at.file%" "%.at.body%" >NUL
  :.at.submit.made
@>"%.at.job%" echo(@rem banix at job %.at.n%: %.at.when% %.at.queue% %USERNAME%
@for /f "delims=" %%D in ("%CD%") do @>>"%.at.job%" echo(@cd /d "%%D"
@>>"%.at.job%" (
  @echo(@echo ---- job %.at.n% at %.at.when%: %%date%% %%time%% ^>^>"%%~dp0at.log"
  @echo(@call "%%ComSpec%%" /d /q /c "%%~dpn0.job.cmd" ^>^>"%%~dp0at.log" 2^>^&1
  @echo(@"%%SystemRoot%%\System32\schtasks.exe" /Delete /TN "\banix-at\job-%.at.n%" /F ^>NUL 2^>NUL
  @echo(@del "%%~dpn0.job.cmd" ^>NUL 2^>NUL
  @echo(@^(goto^) 2^>NUL ^& del "%%~f0"
)
@call :.at.task S4U
  @if errorlevel 1 (@call :.at.task InteractiveToken)
  @if errorlevel 1 (@type "%.at.dir%\schtasks.err" >&2&@del "%.at.job%" "%.at.body%" "%.at.xml%" "%.at.dir%\schtasks.err" >NUL 2>NUL&@echo(%~n0: the Task Scheduler refused the job>&2&@set ".at.rc=1"&@goto :eof)
@del "%.at.dir%\schtasks.err" "%.at.xml%" >NUL 2>NUL
@echo(job %.at.n% at %.at.when%>&2
@goto :eof

@rem at.task(logonType): N in env:ERRORLEVEL
@rem   registerTheTaskOfTheJob(logonType, jobIn.at.job)
@rem   S4U runs the job without a window and needs an elevated console; InteractiveToken runs it minimized.
:.at.task
@set ".at.xml=%.at.dir%\%.at.n%.xml"
@set ".at.arg=/d /c "%.at.job%""
  @if "%~1" == "InteractiveToken" (@set ".at.arg=/d /c start "banix at %.at.n%" /min "%SystemRoot%\System32\cmd.exe" /d /c "%.at.job%"")
@set ".at.arg=%.at.arg:&=&amp;%"
@set ".at.arg=%.at.arg:"=&quot;%"
@set ".at.uid="
  @if "%~1" == "S4U" (@set ".at.uid=<UserId>%USERDOMAIN%\%USERNAME%</UserId>")
@>"%.at.xml%" (
  @echo ^<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task"^>
  @echo ^<RegistrationInfo^>^<Description^>banix at job %.at.n%^</Description^>^</RegistrationInfo^>
)
@for /f "tokens=1* delims==" %%A in ('@set .at.uid 2^>NUL') do @if "%%A" == ".at.uid" @>>"%.at.xml%" echo(^<Principals^>^<Principal id="Author"^>%%B^<LogonType^>%~1^</LogonType^>^<RunLevel^>LeastPrivilege^</RunLevel^>^</Principal^>^</Principals^>
  @if NOT defined .at.uid (@>>"%.at.xml%" echo(^<Principals^>^<Principal id="Author"^>^<LogonType^>%~1^</LogonType^>^<RunLevel^>LeastPrivilege^</RunLevel^>^</Principal^>^</Principals^>)
@>>"%.at.xml%" (
  @echo ^<Triggers^>^<TimeTrigger^>^<StartBoundary^>%.dt.iso%T%.at.hm%:00^</StartBoundary^>^<Enabled^>true^</Enabled^>^</TimeTrigger^>^</Triggers^>
  @echo ^<Settings^>^<DisallowStartIfOnBatteries^>false^</DisallowStartIfOnBatteries^>^<StopIfGoingOnBatteries^>false^</StopIfGoingOnBatteries^>^<StartWhenAvailable^>true^</StartWhenAvailable^>^<ExecutionTimeLimit^>PT0S^</ExecutionTimeLimit^>^</Settings^>
  @echo ^<Actions Context="Author"^>^<Exec^>^<Command^>%SystemRoot%\System32\cmd.exe^</Command^>
)
@for /f "tokens=1* delims==" %%A in ('@set .at.arg') do @if "%%A" == ".at.arg" @>>"%.at.xml%" echo(^<Arguments^>%%B^</Arguments^>
@>>"%.at.xml%" echo ^</Exec^>^</Actions^>^</Task^>
@"%SystemRoot%\System32\schtasks.exe" /Create /F /TN "\banix-at\job-%.at.n%" /XML "%.at.xml%" >NUL 2>"%.at.dir%\schtasks.err"
@goto :eof

@rem at.list(): void
@rem   printEveryWaitingJob()
:.at.list
@for %%F in ("%.at.dir%\*.cmd") do @call :.at.list.one "%%~fF" "%%~nF"
@goto :eof
  :.at.list.one
@echo(%~2| "%SystemRoot%\System32\findstr.exe" /r "^[0-9][0-9]*$" >NUL || @goto :eof
@set ".at.head="
@for /f "usebackq tokens=6-9" %%A in ("%~1") do @if NOT defined .at.head @set ".at.head=%%A %%B %%C %%D"
@for /f "tokens=1-4" %%A in ("%.at.head%") do @if NOT defined .at.qset (@echo(%~2	%%A %%B %%C %%D) else if "%.at.queue%" == "%%C" (@echo(%~2	%%A %%B %%C %%D)
@goto :eof

@rem at.each(routine): void in env:.at.rc
@rem   callTheRoutineForEveryJobNumber(argv)
:.at.each
  @if "%argc%" == "0" (@echo(%~n0: no job given>&2&@set ".at.rc=1"&@goto :eof)
@set ".at.i=0"
  :.at.each.next
@set /a ".at.i+=1"
  @if %.at.i% GTR %argc% (@goto :eof)
@for /f "tokens=1* delims==" %%A in ('@set argv[%.at.i%]') do @if "%%A" == "argv[%.at.i%]" @set ".at.n=%%B"
@set ".at.x="&@for /f "delims=0123456789" %%X in ("x%.at.n%") do @if NOT "%%X" == "x" @set ".at.x=1"
  @if defined .at.x (@>&2 echo(Cannot find jobid %.at.n%&@set ".at.rc=1"&@goto .at.each.next)
  @if NOT exist "%.at.dir%\%.at.n%.cmd" (@>&2 echo(Cannot find jobid %.at.n%&@set ".at.rc=1"&@goto .at.each.next)
@call :%~1
@goto .at.each.next

@rem at.remove(): void
@rem   deleteOneJobAndItsTask(jobIn.at.n)
:.at.remove
@"%SystemRoot%\System32\schtasks.exe" /Delete /TN "\banix-at\job-%.at.n%" /F >NUL 2>NUL
@del "%.at.dir%\%.at.n%.cmd" "%.at.dir%\%.at.n%.job.cmd" >NUL 2>NUL
@goto :eof

@rem at.cat(): void
@rem   printTheCommandsOfOneJob(jobIn.at.n)
:.at.cat
@type "%.at.dir%\%.at.n%.job.cmd"
@goto :eof

@rem at.clean(): void
@rem   removeCommandVariables()
:.at.clean
@for %%P in (.at. .dt. argv[ argk[) do @for /f "delims==" %%V in ('@set %%P 2^>NUL') do @set "%%V="
@set "argc="
@goto :eof

@rem argp.parse(args...): goto main
@rem   parseCommandLineArgumentsInCallerFrame(commandLine)
:.argp.parse
@set ".argp.src=%~f0"&@set ".argp.name=%~n0"&@set ".argp.cli="
  @if NOT exist "%~f0" (@for %%E in (.cmd .bat) do @if exist "%~f0%%E" @set ".argp.src=%~f0%%E")
  :.argp.parse.init
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.begin
  @if defined .argp.err (@goto .argp.parse.fail)
  :.argp.parse.cap
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.cap.pre
@(
  @echo on
  @for %%# in (%%#) do rem # %1 #
) >"%.argp.tmp%"
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.cap.post
  @if defined .argp.end (@goto .argp.parse.run)
@shift /1
@goto .argp.parse.cap
  :.argp.parse.run
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.step
  @if defined .argp.err (@goto .argp.parse.fail)
  @if defined .argp.done (@goto .argp.parse.done)
@call :%.argp.hit%
  @if defined .argp.halt (@set ".argp.halt="&@goto .std.err.out)
@goto .argp.parse.run
  :.argp.parse.done
  @if defined .argp.cli (@echo(argc=%argc%&@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.clean&@set "ERRORLEVEL=0"&@goto .std.err.out)
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.clean
@goto main
  :.argp.parse.fail
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.fail.out
@goto .std.err.out

@rem argp.next(): void
@rem   returnFromHandlerToParser()
:.argp.next
@goto :eof

@rem argp.stop(): void in env:.argp.halt
@rem   endProgramFromHandler()
:.argp.stop
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.clean all
@set ".argp.halt=1"&@goto :eof

@rem argp.take(): goto .argp.ret
@rem   takeValueForHandler()
:.argp.take
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.pop
@goto %.argp.ret%

@rem argp.peek(): goto .argp.ret
@rem   lookAtNextWordForHandler()
:.argp.peek
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.look
@goto %.argp.ret%

@rem argp.need(): void in env:.argp.halt ERRORLEVEL
@rem   failForMissingValue()
:.argp.need
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.need.err
  :.argp.fail
@call "%~dp0..\..\.balib\argp\argp.cmd" :.argp.fail.out
@set ".argp.halt=1"&@goto :eof

@rem std.errOut(): N in env:ERRORLEVEL
@rem   returnFrozenErrorLevel()
:.std.err.out
  @set "ERRORLEVEL="&@call "%WinDir%\System32\cmd.exe" /D /K @exit /B %ERRORLEVEL%
