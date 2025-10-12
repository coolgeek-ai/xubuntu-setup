## Setup Instructions


### Step 1: Upgrade the System

```bash
sudo apt update && sudo apt full-upgrade -y
```

### Step 2: Install Virtualization and Core Components

```bash
sudo apt install qemu-kvm libvirt-clients libvirt-daemon-system bridge-utils libguestfs-tools genisoimage virtinst libosinfo-bin virt-manager dnsmasq-base iptables \
  git curl zsh zsh-syntax-highlighting zsh-autosuggestions fonts-firacode fonts-cantarell

```

### Step 3: Configure libvirt Permissions and Default Network

```bash
sudo adduser "$USER" kvm && \
sudo adduser "$USER" libvirt && \
sudo adduser "$USER" libvirt-qemu && \
sudo systemctl restart libvirtd && \
virsh -c qemu:///system net-autostart default && \
virsh -c qemu:///system net-start default
```

### Step 4: Configure DNS (IPv4 & IPv6)

```bash
nmcli connection modify "Ethernet" \
  ipv4.ignore-auto-dns yes \
  ipv4.dns "8.8.8.8 1.1.1.1" \
  ipv6.ignore-auto-dns yes \
  ipv6.dns "2001:4860:4860::8888 2606:4700:4700::1111" && \
nmcli connection down "Ethernet" && \
nmcli connection up "Ethernet"
```

**Note:** Replace "Ethernet" with your actual connection name (check with `nmcli connection show`).

### Step 5: Apply Kali-style ZSH Configuration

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
