# Kierownik &nbsp; [![bluebuild build badge](https://github.com/lgranie/kierownik/actions/workflows/build.yml/badge.svg)](https://github.com/lgranie/kierownik/actions/workflows/build.yml)

Kierownik is a personal operating system built with [BlueBuild](https://blue-build.org) for my machines:

* [krw-5290](https://github.com/lgranie/kierownik/blob/main/recipes/krw-5290.yml) — **Dell Latitude 5290 2-in-1** — Hyprland
* [krw-8745](https://github.com/lgranie/kierownik/blob/main/recipes/krw-8745.yml) — **Chuwi AuBox 8745** — Hyprland
* [krw-x4cxl](https://github.com/lgranie/kierownik/blob/main/recipes/krw-x4cxl.yml) — headless server (Intel x4cxl)
* [krw-wsl](https://github.com/lgranie/kierownik/blob/main/recipes/krw-wsl.yml) — WSL

Kierownik ships with:

* a headless version with :
  * bash with flyline as default interactive shell
  * a collection of terminal tools ( lsd, zoxide, bat, tv, ... )
  * mise for dev and system tasks
* graphical flavors : Hyprland with scrolling layout as default
  * noctalia / noctalia-greeter, with app theming templates (foot, gtk, qt, hyprland, herdr, herdr-app, ...)
  * flatpak / flathub / bazaar, with a strict sandbox permission baseline (editable via Flatseal)
  * foot terminal
  * some nerd fonts
  * user overrides in `~/.config/hypr/local.lua` — image updates never touch it, so personal tweaks survive
  * noctalia the same: any `~/.config/noctalia/*.toml` overrides the system config (GUI settings win over all)

## Inspirations

* <https://github.com/blue-build/template>
* <https://github.com/secureblue/secureblue>
* <https://github.com/wayblueorg/wayblue>
* <https://github.com/zirconium-dev/zirconium>
* <https://github.com/Zena-Linux/Zena>
* <https://github.com/basecamp/omarchy>

## Installation

### Rebase an existing atomic Fedora installation

To rebase an existing atomic Fedora installation to the latest build:

* Switch to the image :

```bash
run0 bash -c 'bootc switch ghcr.io/lgranie/krw-5290:latest --apply'
```

### ISO

If building on Fedora Atomic, you can generate an offline ISO with the instructions available [here](https://blue-build.org/how-to/generate-iso/#_top). These ISOs cannot unfortunately be distributed on GitHub for free due to large sizes, so for public projects something else has to be used for hosting.

#### From a recipe

if you have run0 (privilege needed)
```bash
bluebuild generate-iso --iso-name krw-5290.iso recipe recipes/krw-5290.yml
```

#### From an image

if you have run0 (privilege needed)
```bash
bluebuild generate-iso --iso-name krw-5290.iso image ghcr.io/lgranie/krw-5290:latest
```

or use mise tasks ( use run0 )
```bash
mise run build:iso 5290
```

### USB installer (bootc-native)

Requires `bcvk` on the host (used by `build:qcow2` and `build:raw`).

```bash
mise run build:raw_installer 5290
# flash .build/krw-installer-5290.raw to USB, boot it; installer starts automatically.
```

Asks disk, user info, timezone, hibernation; installs the booted deployment via `bootc install to-filesystem` (fully offline); live-only overlay (sshd, tty2 autologin, installer service) is stripped from the installed system; first boot asks for password once.

VM test (boots raw as USB + blank target disk, `--installed` boots the target after install):

```bash
mise run vm:raw_installer 5290 [--installed]
```

### WSL

```bash
podman pull ghcr.io/lgranie/kierownik-wsl:latest
podman create --name kierownik-temp ghcr.io/lgranie/kierownik-wsl:latest
podman export kierownik-temp -o kierownik.wsl
podman rm kierownik-temp
wsl --import Kierownik .local/share/kierownik kierownik.wsl
wsl -d Kierownik
```

## Verification

These images are signed with [Sigstore](https://www.sigstore.dev/)'s [cosign](https://github.com/sigstore/cosign). You can verify the signature by downloading the `cosign.pub` file from this repo and running the following command:

```bash
cosign verify --key cosign.pub ghcr.io/lgranie/krw-5290
```
