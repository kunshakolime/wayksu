# Install KernelSU for waydroid on Debian-based Linux distros with DKMS

*Tested on Debian trixie (Kernel 7.3.4)*

## Setup & Usage

1. Stop Waydroid if running:
   ```bash
   waydroid session stop
   ```
2. Run the install script:
   ```bash
   sudo ./kernelsu-dkms.sh
   ```
3. Disable Waydroid AppArmor confinement (see below):
   ```bash
   sudo ./waydroid-apparmor-toggle.sh off
   ```
4. Load KernelSU (rerun if you reboot Linux):
   ```bash
   sudo load-kernelsu
   ```
5. Open Waydroid:
   ```bash
   waydroid show-full-ui
   ```
6. Install the KernelSU Manager in this repo.
7. Install modules and click **Reboot** normally (no need to run `waydroid session stop` after installing modules).

## Tested Modules
- Zygisk Next
- PIF

## AppArmor confinement (kernels >= 6.17, e.g. 7.3.4)

Disable Waydroid's AppArmor confinement before running modules like Zygisk Next:

```bash
sudo ./waydroid-apparmor-toggle.sh off
```

**Why this is necessary:** On Linux kernels `>= 6.17` (AppArmor 5.0's rewritten `AF_UNIX` mediation), passing file descriptors over a UNIX socket from a confined container process (such as `zygote` <-> Zygisk Next) can hit a NULL-pointer dereference in `aa_unix_file_perm()` -> `aa_label_is_subset()` -> `__aa_label_next_not_in_set()`. That kernel oops leaves a spinlock held and freezes/soft-locks the entire host.

Setting Waydroid's LXC profile to `unconfined` skips that AppArmor code path for the container while leaving AppArmor active for everything else on the host. Re-run `sudo ./waydroid-apparmor-toggle.sh off` if `waydroid init -f` or a Waydroid package upgrade regenerates `/var/lib/waydroid/lxc/waydroid/config`.

## Credits
- [supechicken](https://github.com/supechicken) for the [original `kernelsu-dkms.sh` script](https://gist.github.com/supechicken/c0e4dcac64e3d64bed30737bda8a082e/) and the [Waydroid KernelSU fork](https://github.com/supechicken/KernelSU).
