# Omarchy Sandbox

**Windows Sandbox, for Omarchy.** Open a fresh, disposable Omarchy desktop in a
window. Install packages, try shell plugins, break your Hyprland config, open that
file you don't trust. Close the window and all of it is gone. Your system is
never touched.

<p align="center"><img src="assets/omarchy-sandbox.svg" width="128" alt="Omarchy Sandbox icon"></p>

![A sandbox window showing a fresh Omarchy desktop, with fastfetch reporting a KVM/QEMU machine whose root is a tmpfs](assets/screenshot.png)

There is no VM image to build or keep up to date. The sandbox boots **your own
installed Omarchy**, read-only, with a RAM layer on top, so it always matches your
system and costs no disk space.

## Features

- **Disposable by design.** Every change lives in the sandbox's RAM. Closing the
  window frees it all, with nothing to clean up, even after a crash.
- **Room for big installs.** `--disk 20G` moves the sandbox's changes from RAM to
  a temporary file on your disk, for apps too big for memory. It's deleted when
  the window closes.
- **Your Omarchy, always current.** The guest runs your host's kernel and
  packages, so after `omarchy update` the sandbox matches without any rebuild.
- **No root, no image, no daemon.** Runs as your user with KVM. Disk use is a
  15 MB boot image cached in `~/.cache`.
- **A fresh user every time.** The guest gets a clean home from Omarchy's
  defaults. Your real home folder is never shared.
- **`pacman` works.** `sudo pacman -S anything` inside the sandbox, reusing your
  host's package cache instead of downloading again. The sandbox user has no
  password: when `sudo` asks, just press Enter.
- **Full GPU-accelerated Hyprland** in the window (virtio-gpu with VirGL).
- **Super key goes to the guest.** With the pointer over the window, Super
  shortcuts drive the sandbox's Hyprland, not yours.
- **Follows the window size.** Resize or re-tile the window and the guest
  desktop resizes to match.
- **Shared folder.** `~/Sandbox` on your host is `~/Sandbox` in the guest,
  read-write, for moving files in and out.
- **Two-way clipboard** for text and images, with `--clipboard`. Copies that
  password managers mark as secret are never shared.
- **Drag handle.** Hover the window's top edge and a bar appears; drag it to
  move the window, double-click it to toggle tiling.
- **Sound.** Apps in the sandbox play through your speakers, via a virtual
  sound card into your PipeWire. The guest also gets a microphone input
  (not tested yet).
- **Networking** out of the box; `--no-net` for a cut-off sandbox.
- **Other Omarchy channels.** `--channel edge` (or `rc`, `dev`) gives you a
  sandbox switched to that channel's Omarchy, Hyprland and Quickshell (about
  460 MB, a few minutes), to test against it without touching your system;
  `--full` switches everything. See [Testing on other Omarchy channels](#testing-on-other-omarchy-channels).

## Install

As an Omarchy plugin:

```bash
omarchy plugin add https://github.com/mlive1992/omarchy-sandbox --enable
~/.config/omarchy/plugins/mlive1992.omarchy-sandbox/install.sh
```

Or from a checkout:

```bash
git clone https://github.com/mlive1992/omarchy-sandbox
omarchy-sandbox/install.sh
```

`install.sh` installs `qemu-desktop` and `virtiofsd` if they're missing, puts the
`omarchy-sandbox` command in `~/.local/bin`, adds "Sandbox" to the app grid, and
enables the drag-handle plugin. Everything links back to the folder it ran from,
so `omarchy plugin update mlive1992.omarchy-sandbox` (or `git pull`) updates it in place.
Run `omarchy restart shell` afterwards to load changes to the drag handle.

## Use

Open **Sandbox** from the app grid (Super+Alt+Space), or:

```bash
omarchy-sandbox                         # open a sandbox
omarchy-sandbox --no-net                # no network at all
omarchy-sandbox --clipboard             # share the clipboard with the sandbox
omarchy-sandbox --disk 20G              # room for big installs, on disk instead of RAM
omarchy-sandbox --channel edge          # a sandbox switched to another Omarchy channel
OMARCHY_SANDBOX_MEM=4G omarchy-sandbox  # more RAM for the guest (default 3G)
```

The desktop is up about 8 seconds later. Several sandboxes can run at once.

| To                                 | Do                                                   |
| ---------------------------------- | ---------------------------------------------------- |
| Use Super shortcuts in the sandbox | Keep the pointer over its window                     |
| Get your own shortcuts back        | Move the pointer off the window, or press Ctrl+Alt+G |
| Move the window                    | Hover its top edge, then drag the bar                |
| Toggle floating and tiled          | Double-click the bar                                 |
| Move files in or out               | Use `~/Sandbox` on either side                       |
| End the sandbox                    | Close the window                                     |

### Where installed apps go

Everything the sandbox writes (packages, downloads, files in its home folder)
goes to a throwaway layer on top of your read-only system. By default that layer
is RAM, capped at half the guest's memory: about **1.4 GB** of changes with the
default 3 GB. That's plenty for most apps, but a big download fails with
"No space left on device". A package already in your host's pacman cache isn't
downloaded again, so it only costs its installed size.

For bigger installs (a large IDE, a game, a toolchain), give it a disk:

```bash
omarchy-sandbox --disk 20G
```

The sandbox then writes to a sparse file in `~/.cache/omarchy-sandbox/` instead
of RAM. Sizes are in `G` or `T`.

- **Only real use counts.** A 20G disk only takes the space the guest writes, and
  files deleted in the guest give their space back.
- **Still disposable.** The file is deleted when the window closes. One left
  behind by a crash is removed the next time you launch.
- **The trade-off:** writes go to your SSD, so they're slower than RAM, and the
  data is on disk while the sandbox runs.

## Testing on other Omarchy channels

Try a plugin, app or config on RC, Edge or Dev without switching your own system:

```bash
omarchy-sandbox --channel edge          # core switch: Omarchy, Hyprland, Quickshell
omarchy-sandbox --channel edge --full   # the whole system, like `omarchy channel set`
```

1. The sandbox boots as usual, with a disk layer for the upgrade: 20 GB, or
   50 GB with `--full` (sparse, so only what's written takes space; add
   `--disk 80G` for more).
2. At the first login, Omarchy's own update terminal opens and switches the
   sandbox. When `sudo` asks for a password, press Enter (the sandbox user has
   none). Dev also asks you to confirm, like on a real machine.
3. When it's done, Omarchy offers to reboot: say yes. The sandbox restarts on the
   channel's Hyprland and Omarchy shell, keeping everything the switch changed.
4. The drag bar reads **Sandbox · edge · host kernel**.

Your own system stays on its channel, and closing the window deletes everything,
as always. You can also switch by hand: `omarchy-sandbox --disk 50G`, then
`omarchy channel set <channel>` inside.

### Core or full

Each channel pins its own snapshot of Arch Linux's packages, so a real channel
switch moves your whole system to a newer snapshot. Most of that has nothing to
do with Omarchy, so by default the sandbox only switches what Omarchy is made of.

|                       | Core (default)                                                                          | `--full`                                                                     |
| --------------------- | --------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| What it switches      | The channel's Omarchy, Hyprland and Quickshell, and everything they depend on (Qt, Mesa, ...) | Every package, onto the channel's Arch snapshot, as `omarchy channel set` does |
| Stable to Edge        | 151 packages, about 460 MB to download, 1.8 GB written                                  | 486 packages, 5.2 GB to download, 16 GB written                              |
| Time                  | under 3 minutes with the packages cached                                                | about 15 minutes the first time                                              |
| Good for              | Omarchy itself, shell plugins, Hyprland, configs, themes                                | everything else; closest to a real machine                                   |

Core is a partial upgrade: every other package stays at your system's version.
That's fine for what it's meant for, but if something breaks, the mix could be
the cause, and `--full` rules that out.

### The shared package cache

Channel sandboxes keep their downloads in a package cache on your host,
`~/.cache/omarchy-sandbox/pkg`, so a second sandbox on the same channel only
fetches what changed. Packages unused for 30 days are removed at launch, and you
can delete the folder anytime to reclaim the space. A sandbox can write there,
but pacman checks every package's signature before installing it.

### How it differs from a real switch

- **Your host's kernel.** The sandbox always boots your kernel; with `--full`
  the channel's kernel package is installed but not booted. Test userland there
  (shell plugins, Hyprland, apps, configs, scripts), not kernel or driver
  behavior. Omarchy's "Linux kernel has been updated" reboot prompt is answered
  for the sandbox, since no reboot could reach the new kernel; its other prompts
  (Hyprland updated, services to restart, reboot required) still appear.
- **No bootloader or snapshots.** The sandbox has no real `/boot` and its root
  isn't btrfs. pacman's Limine, boot-image and DKMS hooks are off; boot tools
  (`mkinitcpio`, `limine-*`, `efibootmgr`, `bootctl`, `ukify`, `kernel-install`)
  are stand-ins that print "skipped"; and Snapper is off, as on an Omarchy
  install without btrfs.
- **Dev's source checkout** is cloned into the sandbox's home each time (about
  40 MB), and goes with it.

## How it works

```
host                                    guest (QEMU/KVM window)
/usr /etc /opt ─────── virtiofs, ──────▶ read-only lower layers
a few /var folders     read-only         + writable upper layer = /  (RAM, or a disk file with
                                           --disk; wiped on close)
~/Sandbox ─────────── virtiofs ────────▶ ~/Sandbox (read-write)
clipboard ◀────────── virtio-serial ───▶ clipboard (with --clipboard)
your kernel + a 15 MB initramfs ───────▶ boots straight into Omarchy's Hyprland
```

- `bin/omarchy-sandbox` starts one `virtiofsd` per shared folder, each confined
  with Landlock to that folder, then QEMU with a GTK window and VirGL.
- A small mkinitcpio hook (`guest/initcpio`) builds the guest's root: host
  folders below, a tmpfs on top (or, with `--disk`, an ext4 file the host
  formats and deletes afterwards), a fresh home from `/etc/skel`, and the host's
  own services switched off (VPNs, printers, snapshots, timers).
- With `--clipboard`, `bin/omarchy-sandbox-clipboard` runs on both sides to
  sync the clipboard. Each side accepts only text and PNG, up to 16 MiB a copy.
- `guest/omarchy-sandbox-resize` makes the guest follow the window's size.
- The repo root is also an Omarchy shell plugin (`manifest.json`, `Handle.qml`)
  that draws the drag handle.

## Requirements

- Omarchy 4 on x86_64, with Hyprland
- CPU virtualization enabled in the BIOS/UEFI (`/dev/kvm`)
- 8 GB RAM or more; a sandbox uses about 2.5 GB while running
- `qemu-desktop` and `virtiofsd` (installed by `install.sh`)

Tested on the `linux-omarchy` kernel with an Intel + NVIDIA laptop.

## Security

The sandbox is a KVM virtual machine, so what runs inside it can't touch your
host's processes or files beyond what is shared:

- **Read-only:** your host's `/usr`, `/etc` and `/opt`, limited to what your user
  can already read, since the sandbox runs your installed Omarchy. Your machine's
  identity files (`machine-id`, `hostname`, `fstab`, `crypttab`, the boot command
  line, and their backups) are never served: the file server refuses to open
  them, so even root in the sandbox can't read them.
- **`/var`:** only the package database and cache, Omarchy's own state, system
  Flatpaks and the font cache are shared, each on its own. The rest (logs
  including the system journal, spools, other services' state) never leaves
  your host; the sandbox starts its own.
- **Read-write:** `~/Sandbox` only.
- **Clipboard:** not shared, unless you pass `--clipboard`. Then text and images
  go both ways, except copies password managers mark as secret.
- **Network:** QEMU's user-mode network, which can reach the internet and also
  services on your host (at `10.0.2.2`). Use `--no-net` for untrusted things.
- Inside, your user has an empty password: `sudo` asks once per session and Enter
  answers it. That's fine for a throwaway machine, but don't treat the guest as a
  secure place.
- The sandbox's files on your host (the `--disk` image, logs) are readable by
  you alone.

## Known limits

- After a resize, the guest's wallpaper goes blank for a few seconds while
  Omarchy redraws it.
- The clipboard carries text and PNG images, not files; use `~/Sandbox` for files.
- Each sandbox shows Omarchy's first-login notifications, since its user is new.
- Packages updated on the host while a sandbox runs only show up in the next one.

## Troubleshooting

Each sandbox writes its boot console to `~/.cache/omarchy-sandbox/console-<pid>.log`;
`console.log` there always points at the newest. Logs of closed sandboxes are
removed the next time you launch one, so a sandbox that failed to start leaves
its log behind until then.

## Uninstall

```bash
omarchy plugin remove mlive1992.omarchy-sandbox
rm ~/.local/bin/omarchy-sandbox ~/.local/share/applications/omarchy-sandbox.desktop \
   ~/.local/share/icons/hicolor/scalable/apps/omarchy-sandbox.svg
rm -r ~/.cache/omarchy-sandbox
```

`~/Sandbox` is left alone, since it may hold your files.

## License

MIT, see [LICENSE](LICENSE).
