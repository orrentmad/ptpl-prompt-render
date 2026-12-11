# ptpl-prompt-render

A small Bash prompt renderer for cron job templates. It replaces `$NAME` and `${NAME}` placeholders with values from the environment, so prompt files can stay in version control while run details come from the caller.

## Quick start

Render the example cron prompt:

```bash
./bin/ptpl --env-file examples/defaults.env examples/cron.prompt
```

Expected output:

```text
Cron report for nightly-backup
Job: backup-nightly
Schedule: 0 2 * * *
Last status: success
Runs in window: 14
Failures: 0
Owner: platform

Reminder: include the failure count in the handoff note.
```

## How it works

`bin/ptpl` parses options and calls `lib/render.sh`. The renderer scans each line character by character and substitutes two forms:

- `${NAME}` for braced placeholders
- `$NAME` for bare placeholders

Names must match `[A-Za-z_][A-Za-z0-9_]*`. A placeholder with any other shape is left untouched. Missing variables become empty strings unless `--strict` is used.

Environment files use simple `KEY=VALUE` lines. Blank lines and lines starting with `#` are skipped. Values may be wrapped in single or double quotes.

## Options

| Option | Meaning |
| --- | --- |
| `-e, --env-file FILE` | Load defaults from a `KEY=VALUE` file before rendering |
| `-o, --output FILE` | Write the rendered prompt to a file instead of stdout |
| `--strict` | Stop on the first missing placeholder |
| `-h, --help` | Print usage text |
| `-v, --version` | Print the current version |

Exit codes are `0` for success, `1` for rendering or file errors, and `2` for invalid command line usage.

## Examples

A minimal template:

```text
Send the ${JOB_NAME} summary to ${OWNER}.
```

With `JOB_NAME=backup-nightly` and `OWNER=platform` exported in the shell, the result is:

```text
Send the backup-nightly summary to platform.
```

To fail fast in CI or a scheduled wrapper, add `--strict`:

```bash
./bin/ptpl --strict --env-file examples/defaults.env examples/cron.prompt
```

## Project layout

```text
bin/ptpl                 command line entry point
lib/render.sh            placeholder scanner and env loader
examples/cron.prompt     sample cron report template
examples/defaults.env    sample values for the template
tests/run_tests.sh       regression checks
```

## Development and tests

Run the test suite with:

```bash
./tests/run_tests.sh
```

The tests cover braced and bare placeholders, missing values, strict mode, env files, and output files. The project uses only Bash builtins plus standard POSIX tools such as `mktemp`, `mv`, `cat`, and `grep` in tests.

## Limitations

The renderer does not evaluate shell syntax inside templates. It does not support `${NAME:-default}` expressions, command substitution, or recursive expansion. Templates are treated as plain text with placeholders.

## License

MIT. See `LICENSE`.
