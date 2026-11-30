# omarchy-sandbox

A disposable Omarchy desktop in a window, like Windows Sandbox. It boots your own
installed Omarchy (read-only, through virtiofs) in a QEMU/KVM window with a RAM
overlay, so anything you install or change is gone when you close it.

```bash
./install.sh        # command, app grid entry, icon, drag-handle plugin
omarchy-sandbox     # or open "Sandbox" from the app grid (Super+Alt+Space)
omarchy-sandbox --no-net
```

- No base image, no root: the guest uses your host's `/usr`, `/etc`, `/var`, `/opt` read-only,
  and a fresh home. `/home`, `/root` and `/run` are never shared.
- `~/Sandbox` is shared read-write for moving files in and out.
- Text and PNG clipboard sync both ways.
- The guest resizes with the window; hover the top edge to get a drag handle.
- The user has passwordless `sudo` inside the guest; it is throwaway.

Needs: `/dev/kvm`, `qemu-desktop`, `virtiofsd`, Omarchy 4. Boot is about 8 s.

## License

MIT, see [LICENSE](LICENSE).
