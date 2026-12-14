# Xubuntu Setup

One-shot Bash script that upgrades Xubuntu, installs KVM/libvirt virtualization, and applies the Kali Linux look (ZSH and Xfce desktop).

## Quick Start

Run it in a terminal inside your Xfce session, as a normal user (not with `sudo`); the script asks for your password when needed.

```bash
wget -qO- https://raw.githubusercontent.com/coolgeek-ai/xubuntu-setup/main/setup.sh | bash
```

To review the script before running it:

```bash
wget https://raw.githubusercontent.com/coolgeek-ai/xubuntu-setup/main/setup.sh
less setup.sh
bash setup.sh
```

Reboot when it finishes. The script is safe to run again if it stops partway (for example, after a network error).

## Requirements

- Xubuntu on x86-64
- A user account with `sudo` access
- Internet connection
- Hardware virtualization (Intel VT-x / AMD-V) enabled in BIOS/UEFI for KVM acceleration

## What It Does

1. **Upgrades the system** with `apt-get full-upgrade`.
2. **Installs packages:** QEMU, libvirt, virt-manager and related tools, plus Git, curl, ZSH, ZSH plugins, Fira Code and Cantarell fonts.
3. **Configures libvirt:** adds your user to the `kvm` and `libvirt` groups, then enables and starts the `default` network.
4. **Applies Kali-style ZSH:** installs Kali's `.zshrc` and themes, and sets ZSH as your login shell.
5. **Applies the Kali desktop:**

| Setting | Value |
|---|---|
| Style and window manager theme | Kali-Dark |
| Icons | Flat-Remix-Blue-Dark |
| Cursor | Adwaita |
| Fonts | Cantarell 11, Fira Code Medium 10 |
| Default terminal | QTerminal with Kali's config (FiraCode, Kali-Dark) |
| Xfce Terminal color preset | Kali |
| Panel, menu, wallpaper | Kali defaults |

The login screen, boot splash and GRUB theme are not changed.

## Notes

- Your Xfce settings are backed up to `~/.config/xfce4.bak.<timestamp>`. Panel items that launch Kali-only tools may not work on Xubuntu.
- Config files you have edited are kept during the upgrade.

- An existing `~/.zshrc` is backed up to `~/.zshrc.bak.<timestamp>` before being replaced.
- Kali theme files are copied into `/usr/share/`, overwriting files with the same names.
- Kali files come from the latest `kali-rolling` packages, so results follow current Kali and may change over time.

## References
- [Whonix for KVM](https://www.whonix.org/wiki/KVM#Debian)
- [Kali Linux Packages/kali-themes](https://gitlab.com/kalilinux/packages/kali-themes)
- [Kali Linux Packages/kali-defaults](https://gitlab.com/kalilinux/packages/kali-defaults/)
