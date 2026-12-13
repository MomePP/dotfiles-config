---
description: Physical devices; read before flashing, monitoring or testing a board
condition: '(-t|--target)[= ]?\s*(upload|erase)|--upload-port|esptool|espefuse|espsecure|/dev/(cu|tty)\.|pio device monitor|idf\.py .*(flash|monitor)|picotool|dfu-util|avrdude'
repeatMode: after-gap
scope: "tool:bash, tool:eval"
---

Flashing a development build to a test board the work already uses needs no
question. Leave alone any device the user is using. Ask before writing
eFuses, secure boot or flash encryption, or touching a device that ships.

- Pick a device by serial number or MAC, never by port name; ports renumber.
- Take the device's lock first: `mkdir /tmp/<repo>-<resource>.lock` with an
  `owner` file (agent, worktree, task, start time); remove it when done.
- No firmware backup before a write and no restore after. Leave each board
  on the last image the work needed.
- End every board session by listing, per board touched: serial number, repo,
  commit, build env, coffee or not, any throwaway code in it (probes, hang
  watches), and whether it answers over USB.
