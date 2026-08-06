# Two-machine setup — laptop + desktop

Written 2026-08-04. Turns the desktop into an always-on services box and shares one
cursor/keyboard across both screens.

## Routing principle

Route work by **interactivity and uptime, not by power**. The laptop (i5-11400H, GTX 1650) is the
stronger machine on every axis. The desktop's value is being always-on and not-the-laptop.

| Laptop | Desktop |
|---|---|
| Gaming, GPU work | File storage, backups, sync |
| Local AI / inference | Downloads, media serving |
| Anything latency-sensitive | Long unattended jobs |
| Dev work you're watching | Anything that should stay on 24/7 |

Offload to the desktop only to keep the laptop *free* while gaming — never expecting it to be faster.

## Current state (measured 2026-08-04)

**Laptop** — `LAPTOP-2D6248VE`, Wi-Fi `192.168.1.201/24`, gateway `192.168.1.1`, workgroup `WORKGROUP`

Already installed: PowerToys 0.100.2, Syncthing, RustDesk 1.4.9.
No usable `java` on PATH (only Java Auto Updater).

> The Ethernet adapter sits on `192.168.137.1/24` — that's the Windows Internet Connection Sharing
> subnet. Harmless, but don't confuse it with the real LAN. Both machines should be on `192.168.1.x`.

**Desktop** — no OS yet. Getting Windows 11 Home applied to the 477 GB Samsung.

## Order of operations

1. **Windows onto the Samsung** (in progress) — DISM apply + `bcdboot`, then move the drive.
2. **`01-desktop-provision.ps1`** — elevated on the desktop. Static IP, no-sleep, SMB shares,
   firewall rules, rename. Reboot after.
3. **BIOS: "Restore on AC Power Loss"** so it returns after an outage.
4. **`02-desktop-services.ps1`** — elevated on the desktop. Run with no switches first; it prints
   the plan and changes nothing.
5. **Mouse Without Borders** — see below.
6. **`03-laptop-backup.ps1 -DryRun`** on the laptop, then `-Register` for the nightly task.

## Mouse Without Borders

PowerToys is already on the laptop, so this is config, not install.

1. Desktop: PowerToys → **Mouse Without Borders** → enable → **New key**. It shows a security key
   and its machine name.
2. Laptop: PowerToys → Mouse Without Borders → enter that key + the desktop's name → **Connect**.
3. Drag the machine tiles so they match your physical screen layout — the cursor crosses at the
   edge you set here.
4. Both machines must be on the **same LAN** with the network profile set to **Private**.
   `01-desktop-provision.ps1` opens TCP `15100-15104` and forces Private.

It shares cursor, keyboard, clipboard, and file drag-and-drop. It does **not** share compute —
each machine renders its own screen. That's why it beats streaming here: nothing gets encoded,
so the GTX 770 never has to transcode a video feed.

## Backups

`03-laptop-backup.ps1` mirrors ~3.9 GB across ~19,900 files:

| Source | Size |
|---|---|
| `Desktop\Hirelings` | 87 MB |
| `Desktop\Hirelings-builds` | 32 MB |
| `Desktop\schemwork` | 324 MB |
| `curseforge\minecraft\Instances` | 3,438 MB |
| `OneDrive\Documents\RobloxProjects` | 10 MB |

**`/MIR` deletes at the destination what no longer exists at the source.** It's a mirror, not an
archive — delete a project and the next run kills the copy too. Each source gets its own
destination subfolder so a mirror can never reach outside its lane. Run `-DryRun` first.

## Minecraft server

Target is instance `121`: **MC 1.21.1, NeoForge 21.1.241, 80 mods** — needs **Java 21**.

Not all 80 mods will carry over; client-only mods crash a dedicated server. Copy across
selectively and expect to trim.

## Gotchas found the hard way

- **Windows 11 Home cannot host Remote Desktop.** RDP *server* is Pro-only. Headless admin has to
  go through RustDesk — which is why it's already installed.
- **Force IPv4 on large Microsoft/CDN downloads.** The Fastly IPv6 path resets the TLS handshake on
  this network; `curl -4` fixes it outright. Cost an hour on the Win11 ISO.
- **Don't parallelise CDN downloads here.** Long-lived background range requests stall at zero bytes
  even at 3 streams, while a single foreground stream runs fine at ~3 MB/s. Not worth the fight.
- **`winget` can't be driven from Claude's sandboxed shell** ("Access is denied", and Windows throws
  a red *"This app can't run on your PC"* popup). It works fine in a normal terminal. Run the
  services script yourself on the desktop.
- **The laptop's NVMe sits behind Intel VMD/RST.** Anything booting outside Windows sees no drives.
  Always clone/apply live from within Windows on that machine. See `ssd-migration-2026-08` notes.
