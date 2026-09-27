## Setup Instructions


### Step 1: Upgrade the System

```bash
sudo apt update && sudo apt full-upgrade -y
```

### Step 2: Install Virtualization and Core Components

```bash
sudo apt install qemu-system-x86 libvirt-clients libvirt-daemon-system bridge-utils libguestfs-tools genisoimage virtinst libosinfo-bin virt-manager dnsmasq-base iptables \
  git curl zsh zsh-syntax-highlighting zsh-autosuggestions fonts-firacode fonts-cantarell

```

### Step 3: Configure libvirt Permissions and Default Network

```bash
sudo usermod -aG kvm,libvirt "$USER" && \
sudo systemctl restart libvirtd && \
virsh -c qemu:///system net-autostart default && \
virsh -c qemu:///system net-start default
```

### Step 4: Apply Kali-style ZSH Configuration

```bash
curl -fsSL https://gitlab.com/kalilinux/packages/kali-defaults/-/raw/kali/master/etc/skel/.zshrc -o "$HOME"/.zshrc && \
git clone --depth=1 https://gitlab.com/kalilinux/packages/kali-themes.git /tmp/kali-themes && \
sudo cp -a /tmp/kali-themes/share/. /usr/share/ && \
rm -rf /tmp/kali-themes && \
chsh -s "$(command -v zsh)"
```

**Note:** Logout and login again for ZSH to take effect.


## References
- [Whonix for KVM](https://www.whonix.org/wiki/KVM#Debian)
- [Kali Linux Packages/kali-themes](https://gitlab.com/kalilinux/packages/kali-themes)
- [Kali Linux Packages/kali-defaults](https://gitlab.com/kalilinux/packages/kali-defaults/)
