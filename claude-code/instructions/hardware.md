## Hardware

Flashing a development build to a test board the work already uses is a
small decision: do it without asking, under the rules below, and report what
is on the board. Still ask before writing eFuses, secure boot or flash
encryption, or touching a device that ships or that the user is using.

When the work flashes, configures or tests a physical device:

- Pick a device by its serial number or MAC, never by its port name; ports
  renumber.
- Leave alone any device the user is using. Take the device's shared lock
  (Coordinated work) before touching it.
- No firmware backup before a write and no restore afterwards (owner,
  2026-11-27: the boards are development boards, and backups and restores
  only cost tokens and build and flash time). Leave each board on the last
  image the work needed.
- End every board session by listing what each board touched now runs:
  serial number, repo, commit, build env, coffee or not, any throwaway code
  in it (probes, hang watches), and whether it answers over USB.
