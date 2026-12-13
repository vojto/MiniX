# Logging

MiniX writes one log file per day, so we can see how it really behaves while it's used.

**Where:** `~/Library/Containers/<bundle id>/Data/Library/Logs/MiniX/minix-YYYY-MM-DD.log`
(the app is sandboxed). Files older than 14 days are deleted at launch.
The same lines go to Console.app under the subsystem `MiniX`.

**Format:** `2026-12-11 09:48:29.432 INFO [area] message`

| Area | What it logs |
|---|---|
| `app` | Launch, with version and macOS version |
| `accounts` | Accounts loaded, sign in/out, token renewals, Keychain problems |
| `auth` | Token requests to X and their errors |
| `x` | Every X API call: endpoint, status, time, size, and `limit-left` (calls left in X's 15-minute window) |
| `sync` | What each refresh found, thread updates (or why they were skipped), posts and replies sent |
| `ui` | Accounts and threads opened, refreshes started, every error alert the user saw |

**Never logged:** tokens, post text, anything typed. Only IDs, counts, handles, timings and errors.
The repo is public, so keep it that way.

## Daily review

A scheduled task in the Claude desktop app (`minix-log-review`) reads the new log lines every day.
If it finds a bug, it fixes it on a branch, opens a pull request, and emails Vojto.
