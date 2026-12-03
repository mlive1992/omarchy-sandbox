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
- **`pacman` works.** `sudo pacman -S anything` inside the sandbox, without a
  password, reusing your host's package cache instead of downloading again.
- **Full GPU-accelerated Hyprland** in the window (virtio-gpu with VirGL).
- **Super key goes to the guest.** With the pointer over the window, Super
  shortcuts drive the sandbox's Hyprland, not yours.
- **Follows the window size.** Resize or re-tile the window and the guest
  desktop resizes to match.
- **Shared folder.** `~/Sandbox` on your host is `~/Sandbox` in the guest,
  read-write, for moving files in and out.
- **Two-way clipboard** for text and images. Copies that password managers
  mark as secret are never shared.
- **Drag handle.** Hover the window's top edge and a bar appears; drag it to
  move the window, double-click it to toggle tiling.
- **Sound.** Apps in the sandbox play through your speakers, via a virtual
  sound card into your PipeWire. The guest also gets a microphone input
  (not tested yet).
- **Networking** out of the box; `--no-net` for a cut-off sandbox.

## Install

As an Omarchy plugin:

```bash
omarchy plugin add https://github.com/mlive1992/omarchy-sandbox --enable
~/.config/omarchy/plugins/omarchy-sandbox/install.sh
```

Or from a checkout:

```bash
git clone https://github.com/mlive1992/omarchy-sandbox
omarchy-sandbox/install.sh
```

`install.sh` installs `qemu-desktop` and `virtiofsd` if they're missing, puts the
`omarchy-sandbox` command in `~/.local/bin`, adds "Sandbox" to the app grid, and
enables the drag-handle plugin. Everything links back to the folder it ran from,
so `omarchy plugin update omarchy-sandbox` (or `git pull`) updates it in place.
Run `omarchy restart shell` afterwards to load changes to the drag handle.

## Use

Open **Sandbox** from the app grid (Super+Alt+Space), or:

```bash
omarchy-sandbox                         # open a sandbox
omarchy-sandbox --no-net                # no network at all
omarchy-sandbox --disk 20G              # room for big installs, on disk instead of RAM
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

### Trying another Omarchy channel

You can test a plugin or app on RC, Edge or Dev without switching your system:

```bash
omarchy-sandbox --disk 50G
```

Then, inside the sandbox, run `omarchy channel set rc` (or `edge`, `dev`). Your
host stays on its own channel. A switch upgrades hundreds of packages, so give it
room: going from Stable to Dev wrote about 21 GB, and Omarchy wants 10 GB free
on top of that. The disk file only takes what's written, and it's deleted on close.

What to expect:

- **The sandbox keeps running your host's kernel.** The channel's kernel package
  gets installed but isn't booted, so use it for userland testing (shell
  plugins, Hyprland, configs, apps), not for kernel behavior.
- **Bootloader steps are skipped.** The sandbox has no real `/boot`, so pacman's
  Limine, boot-image and DKMS hooks are turned off inside it. A hook that the
  switch itself installs still runs once and reports an error; run
  `omarchy update` afterwards and the update finishes.
- **A few migrations still report errors**: ones that rebuild the boot image or
  manage btrfs snapshots. The channel switch itself completes.
- **Dev's source checkout lives in the sandbox's home**, so each sandbox clones
  it again.

## How it works

```
host                                    guest (QEMU/KVM window)
/usr /etc /var /opt ── virtiofs, ──────▶ read-only lower layers
                       read-only         + writable upper layer = /  (RAM, or a disk file with
                                           --disk; wiped on close)
~/Sandbox ─────────── virtiofs ────────▶ ~/Sandbox (read-write)
clipboard ◀────────── virtio-serial ───▶ clipboard
your kernel + a 15 MB initramfs ───────▶ boots straight into Omarchy's Hyprland
```

- `bin/omarchy-sandbox` starts one `virtiofsd` per shared folder, each confined
  with Landlock to that folder, then QEMU with a GTK window and VirGL.
- A small mkinitcpio hook (`guest/initcpio`) builds the guest's root: host
  folders below, a tmpfs on top (or, with `--disk`, an ext4 file the host
  formats and deletes afterwards), a fresh home from `/etc/skel`, and the host's
  own services switched off (VPNs, printers, snapshots, timers).
- `bin/omarchy-sandbox-clipboard` runs on both sides to sync the clipboard.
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

- **Read-only:** your host's `/usr`, `/etc`, `/var` and `/opt`, limited to what
  your user can already read. Files only root can read stay unreadable.
- **Read-write:** `~/Sandbox` only.
- **Clipboard:** shared both ways.
- **Network:** QEMU's user-mode network, which can reach the internet and also
  services on your host (at `10.0.2.2`). Use `--no-net` for untrusted things.
- Inside, your user has no password and passwordless `sudo`. That's fine for a
  throwaway machine, but don't treat the guest as a secure place.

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
omarchy plugin remove omarchy-sandbox
rm ~/.local/bin/omarchy-sandbox ~/.local/share/applications/omarchy-sandbox.desktop \
   ~/.local/share/icons/hicolor/scalable/apps/omarchy-sandbox.svg
rm -r ~/.cache/omarchy-sandbox
```

`~/Sandbox` is left alone, since it may hold your files.

## License

MIT, see [LICENSE](LICENSE).
