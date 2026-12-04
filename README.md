# at

at, atq and atrm for Windows: commands that run once, later, through the Task Scheduler.

| field | value |
|---|---|
| kind | cli |
| version | 0.1.0 |
| category | system |
| bin | `at` `atq` `atrm` |
| depends | [argp][] [dt][] |
| license | MIT |

```bat
echo shutdown /r /t 0| at 03:00 tomorrow
at -f nightly.cmd 23:30
at now + 2 hours < cleanup.cmd
atq
at -c 4
atrm 4
```

`at TIME [DATE] [+ N UNIT]` reads commands from standard input (end with Ctrl+Z, Enter) or from `-f FILE` and runs them once with `cmd.exe`, as you, in the folder `at` was called from. TIME is `HH:MM`, `HHMM`, `9am`, `9 pm`, `now`, `noon`, `midnight` or `teatime`; DATE is `today`, `tomorrow`, `YYYY-MM-DD`, `MM/DD/YY` or `DD.MM.YYYY`; the offset is `+ N minutes`, `hours`, `days` or `weeks`. A time that has passed today means tomorrow. `atq` (`at -l`) lists the jobs, `-q` picks a queue, `at -c N` prints the commands of a job, `atrm N...` (`at -r`) removes jobs.

## How it runs

- Each job is a task `job-N` in the folder `\banix-at\` of the Task Scheduler, registered from XML, so it runs on battery too and starts later if the computer was off at its time.
- The commands are kept in `%APPDATA%\banix\at\N.job.cmd`; what they print goes to `%APPDATA%\banix\at\at.log`. After the run the job removes its task and files.
- From an elevated console the job runs without a window, whether you are logged on or not (S4U). Otherwise it runs while you are logged on, in a minimized console window.

The Task Scheduler (`schtasks.exe`) and `cmd.exe` are all it needs. A package of [banix](https://github.com/slnknrr-dev/banix-system-in-batchfile-for-sysadmin), a Unix-like userland for Windows written in batch.

## Limitations

- Output is logged, not mailed. Names of months (`at 10:00 Jul 31`) and `batch` are not there.
- A job started without elevation shows a minimized window while it runs; a job of an elevated console has no network credentials (S4U), so it cannot reach shares that need your password.

## Install

```bat
batget install at
```

## Status

Works. The test in `test/` runs in CI against the commands as batget installs them and as single `.bat` files: it registers, lists, prints and removes a job and checks the time parser.

## License

MIT, see [LICENSE.md](LICENSE.md). По-русски: [README_RU.md](README_RU.md).

[argp]: https://github.com/slnknrr-dev/argp-lib-in-batchfile-for-pm_batget
[dt]: https://github.com/slnknrr-dev/dt-lib-in-batchfile-for-pm_batget
