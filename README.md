# NOCOS Ubuntu Preseed Generator

```
███╗    ██╗   ██████╗    ██████╗    ██████╗    ███████╗
████╗   ██║  ██╔═══██╗  ██╔════╝   ██╔═══██╗   ██╔════╝
██╔██╗  ██║  ██║   ██║  ██║        ██║   ██║   ███████╗
██║╚██╗ ██║  ██║   ██║  ██║        ██║   ██║   ╚════██║
██║ ╚████║   ╚██████╔╝  ╚██████╗   ╚██████╔╝   ███████║
╚═╝  ╚═══╝    ╚═════╝    ╚═════╝    ╚═════╝    ╚══════╝
```

Interactive wizard for generating Ubuntu Server preseed and autoinstall configuration files. Makes automated server provisioning easy and (dare we say) fun.

## Features

- **Interactive wizard** - Guides you through all configuration options with explanations
- **Deployment presets** - Pre-configured packages for common server types:
  - Minimal Server
  - Web Server (Nginx + PHP)
  - LAMP Stack
  - Docker Host
  - PostgreSQL Server
  - MongoDB Server
  - DNS Server (BIND9)
  - Kubernetes Node
  - Development Box
- **Multiple output formats**:
  - Cloud-init autoinstall (Ubuntu 20.04+)
  - Legacy preseed (Debian installer)
  - Post-installation scripts
  - GRUB boot entries
- **Security-focused defaults** - UFW firewall, SSH hardening, automatic updates
- **GitHub integration** - Pull configurations directly during installation

## Quick Start

```bash
# Clone the repository
git clone https://github.com/ray-berg/unattended-linux.git
cd unattended-linux

# Run the generator
./ubuntu-preseed-generator.sh
```

## Requirements

- Bash 4.0+
- `openssl` or `python3` (for password hashing)

## Usage

### Running the Generator

```bash
./ubuntu-preseed-generator.sh
```

The wizard will guide you through:

1. **Deployment type** - Choose a preset or customize
2. **Basic info** - Hostname, domain
3. **User account** - Username, password, SSH keys
4. **Locale** - Timezone, keyboard, language
5. **Network** - DHCP or static IP configuration
6. **Disk** - Partitioning scheme (direct, LVM, encrypted)
7. **Ubuntu version** - 20.04, 22.04, or 24.04 LTS
8. **GitHub URL** - For remote installation (optional)

### Output Structure

Generated files are placed in `output/<hostname>/`:

```
output/
└── myserver/
    ├── user-data        # Cloud-init autoinstall config
    ├── meta-data        # Cloud-init metadata
    ├── vendor-data      # Cloud-init vendor data
    ├── preseed.cfg      # Legacy preseed format
    ├── post-install.sh  # Post-installation script
    ├── grub-entry.cfg   # Sample GRUB menu entry
    └── README.md        # Server-specific documentation
```

## Installation Methods

### Method 1: USB with Cloud-init

1. Create bootable USB with Ubuntu Server ISO
2. Create a FAT32 partition labeled `cidata`
3. Copy `user-data`, `meta-data`, and `vendor-data` to the partition
4. Boot from USB - installation proceeds automatically

### Method 2: Network Boot (PXE)

Add to your GRUB configuration:

```
menuentry "Install Ubuntu - myserver (Autoinstall)" {
    linux /casper/vmlinuz autoinstall ds=nocloud-net\;s=http://YOUR_SERVER/output/myserver/ ---
    initrd /casper/initrd
}
```

### Method 3: Direct from GitHub

If you've pushed your configs to GitHub, boot with:

```
autoinstall ds=nocloud-net;s=https://raw.githubusercontent.com/ray-berg/unattended-linux/main/output/myserver/
```

### Method 4: HTTP Server

1. Host the output directory on any HTTP server
2. Boot installer with kernel parameter pointing to your server

## Post-Installation

After the server reboots, run the post-install script to complete setup:

```bash
# If hosted on GitHub
curl -fsSL https://raw.githubusercontent.com/ray-berg/unattended-linux/main/output/myserver/post-install.sh | sudo bash

# Or locally
sudo ./post-install.sh
```

## Configuration Reference

### Deployment Types

| Type | Packages Installed |
|------|-------------------|
| `minimal` | vim, curl, wget, htop, tmux |
| `webserver` | nginx, php-fpm, certbot |
| `lamp` | apache2, mysql-server, php |
| `docker` | Docker CE, docker-compose |
| `postgresql` | PostgreSQL with contrib |
| `mongodb` | MongoDB (via post-install) |
| `dns` | BIND9 with utilities |
| `kubernetes` | containerd, kubeadm, kubectl |
| `development` | git, build tools, languages |

### Security Options

- Root login disabled (always)
- SSH password authentication enabled (can add keys)
- UFW firewall enabled
- Automatic security updates configured
- Customizable SSH port
- **Optional passwordless sudo** - Enable NOPASSWD for automation use cases

## Directory Structure

```
nocos-preseed/
├── ubuntu-preseed-generator.sh  # Main generator script
├── header.txt                   # ASCII art header
├── README.md                    # This file
├── LICENSE                      # MIT License
├── .gitignore                   # Git ignore rules
└── output/                      # Generated configurations
    └── <hostname>/              # Per-server output
```

## Contributing

Contributions welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Submit a pull request

## License

MIT License - see [LICENSE](LICENSE) for details.

## Acknowledgments

- Ubuntu Server team for autoinstall/cloud-init
- The open source community

---

*Made with care by NOCOS. May your servers be stable and your uptime legendary!*
