# Optional CachyOS gaming setup

Keep this separate from the portable desktop manifest. First inspect the live machine with `../linux/audit-hardware.sh` (or run `./linux/audit-hardware.sh` from the repository root). The historical VM inventory is not proof of current installed packages.

Use the [official CachyOS repository guide](https://wiki.cachyos.org/features/optimized_repos/) if you choose to add its repositories to stock Arch. Enable Arch multilib for 32-bit gaming. Install the driver that matches the kernel you actually boot (stock `nvidia-open` for stock linux, or the matching CachyOS kernel module for linux-cachyos); install matching `nvidia-utils` and `lib32-nvidia-utils` in the same full upgrade. Do not switch kernels or repositories during desktop configuration automatically. Retain a known-good fallback kernel and boot entry.

Once the desired repositories are configured and verified, inspect `pacman -Si cachyos-gaming-meta cachyos-gaming-applications`. The former is the gaming dependencies profile; the latter adds applications and launchers. For a minimal setup prefer the dependencies and Steam rather than every launcher:

```sh
sudo pacman -Syu --needed cachyos-gaming-meta steam
```

Review the transaction before accepting. Optional tools include MangoHud and Gamescope. Verify `nvidia-smi`, Vulkan, XWayland and a real game before removing the old system. See the [CachyOS gaming guide](https://wiki.cachyos.org/configuration/gaming/). This module intentionally does not install or configure repos, kernels or gaming packages automatically.
