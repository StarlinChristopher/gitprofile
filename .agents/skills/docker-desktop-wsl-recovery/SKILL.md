---
name: docker-desktop-wsl-recovery
description: Safely diagnose Docker Desktop on Windows when its WSL engine cannot start, a Docker data VHDX cannot be attached, or containerd crashes with metadata corruption. Preserve user data and stop before destructive recovery.
---

# Docker Desktop WSL recovery

## Safety boundary

- Treat every Docker data VHDX, backup, and recovery image as user data. Never delete, overwrite, rename, move, compact, replace, format, or unregister it.
- Never use `wsl --unregister`, Docker Desktop factory reset, disk repair/write tools, direct containerd database edits, or metadata deletion as a diagnostic shortcut.
- Do not use `wsl --shutdown` or restart Windows without explicit authorization. Stop if a disk cannot be detached cleanly or if the physical disk reports warnings.
- Work only on a verified copy when inspecting or repairing a filesystem or database. Confirm the backup hash and available free space first; do not assume same-sized files are interchangeable.

## Capture evidence before recovery

1. Record the exact error, timestamp, Docker Desktop logs, WSL state, and Windows session elevation.
2. Run `docker ps -a`, `wsl --status`, and `wsl --list --verbose`. If Docker is unavailable, report that limitation rather than treating empty output as an empty engine.
3. Inspect Docker Desktop host logs under `%LOCALAPPDATA%\Docker\log\host\` and WSL VM logs under `%LOCALAPPDATA%\Docker\log\vm\`. Record the full failure and surrounding startup messages.
4. For disk-attachment errors, record the configured VHDX path, expected WWID, `Get-VHD` state, `wsl --mount`/`wsl --unmount` results, and Windows disk/storage health. Do not guess which `sd*` device is Docker's disk; compare the complete WWID.
5. For `bbolt` page assertions, treat containerd metadata as corrupt until proven otherwise. Find the named database and preserve the original before considering any repair. Do not delete metadata to force a fresh start.

## Safe diagnostic actions

- Check `Get-VHD -Path <path>`, the configured Docker data directory, the exact VHDX path, file ACLs, the D: volume health, free space, WSL distribution state, and whether Docker Desktop is already running.
- A one-time `wsl --mount --bare --vhd <path>` is permissible only when Docker Desktop is fully stopped, the exact VHDX path is verified, and the resulting WWID is checked read-only. It does not repair filesystem/database corruption.
- Do not attempt to detach disks by an unverified identifier. If the exact-path detach fails or host and WSL attachment state disagree, stop and preserve the evidence.
- Do not repeatedly start Docker Desktop against a known-corrupt containerd metadata database. Use recovery backups only after comparing cryptographic hashes and establishing which snapshot is valid.

## Recovery and verification

- If a safely attached disk becomes visible and its WWID matches, but containerd still panics, stop repeated restarts. This is a metadata/data recovery incident, not an application build or source-code bug.
- Escalate database salvage or restoration to a controlled process using a verified copy, Docker Support, or a qualified recovery operator. Require explicit user authorization before any action that changes or discards container/image metadata or VHDX data.
- After an authorized recovery, verify the Docker engine with `docker info`, `docker ps -a`, and a small non-destructive health check. Re-run only the project checks that were blocked by the daemon.
- Report the last verified state, files preserved, failed checks, and the precise next action. Never claim Docker is recovered until engine commands succeed.
