<div align="center">

<img width="2171" height="724" alt="43pr_dotfiles_combined" src="assets/banner.png" />

<p align="center">
<img src="https://img.shields.io/badge/HYPRLAND-0.57-667A82?style=flat&labelColor=101418" height="20" alt="Hyprland">
<a href="https://discord.gg/j32UAE4WFP"><img src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fdiscord.com%2Fapi%2Finvites%2Fj32UAE4WFP%3Fwith_counts%3Dtrue&query=%24.approximate_member_count&style=flat&logo=discord&logoColor=ffffff&label=DISCORD&labelColor=101418&color=7289a8" height="20" alt="Discord"></a>
<a href="https://www.youtube.com/@43PR"><img src="https://img.shields.io/badge/YOUTUBE-SUBSCRIBE-b05a63?style=flat&logo=youtube&logoColor=ffffff&labelColor=101418" height="20" alt="YouTube"></a>
<a href="https://ko-fi.com/43pr"><img src="https://img.shields.io/badge/SUPPORT-KOFI?style=flat&logo=ko-fi&logoColor=ffffff&label=KO--FI&labelColor=101418&color=9a6570" height="20" alt="Ko-Fi"></a>
</p>

<b><a href="#features">Features</a>  ·  <a href="#keybinds">Keybinds</a>  ·  <a href="#installation">Installation</a></b>

</div>

<img width="1920" height="1080" alt="1793227457" src="assets/desktop.png" />

<p align="center">
  <sub>
    <b>English</b> · <a href="docs/README.es.md">Español</a> · <a href="docs/README.ru.md">Русский</a>
  </sub>
</p>

<details>
<summary><b>✧ Q&A</b></summary>

<br>

**What is this?**
---
A fully customizable desktop with a bar, app launcher, wallpaper picker and more, all adjustable from menus. It's built on **Hyprland** (window manager) and **Quickshell** (what the bar and menus are made with). Goals? Keep things simple, practical, productive, and easy to customize, so you can make it look however you want.

**Which distros are supported?**
---
Arch-based distributions: Arch, CachyOS, EndeavourOS, Manjaro, etc.

**Where can I get help?**
---
Join the Discord. Issues are solved faster there.

<a href="https://discord.gg/j32UAE4WFP"><img src="https://img.shields.io/badge/DISCORD-7289a8?style=flat&logo=discord&logoColor=ffffff" height="24" alt="Discord"></a>

**I'm new to Linux, where do I start?**
---
I recommend watching this CachyOS tutorial:

<a href="https://www.youtube.com/watch?v=8WVk2ntV9Mo"><img src="https://img.shields.io/badge/YOUTUBE-CACHYOS%20TUTORIAL-b05a63?style=flat&logo=youtube&logoColor=ffffff&labelColor=101418" height="24" alt="CachyOS Tutorial on YouTube"></a>

**Do I need a fresh install?**
---
A mostly clean install is recommended. Replaced configs are backed up automatically.

**What hardware do I need?**
---
- RAM: 4 GB minimum, 8 GB recommended.
- GPU: Intel, AMD or NVIDIA with compatible Wayland drivers.
- Display: FHD or higher recommended.

Will it run on old laptops? Yes. I made this project on a 6th-gen i5 Dell laptop with integrated graphics, so it should run really smoothly on other potatoes too :)

</details>

## Features

- **Quickshell** — Fast, lightweight, customizable desktop components.
- **Bar** — Customizable bar with quick shortcuts, system tray, stats, and more.
- **Settings** — System settings, customize appearance, themes, bar, launcher, etc.
- **Themes** — 28 Popular themes, with fast edit options and custom theme support.
- **Wallpaper picker** — Wallpaper-based color generation, and live wallpapers.
- **App Launcher** — App search, clipboard history, and opacity controls.
- **Widgets** — Music visualizer, clock, lyrics, + audio reactive wallpaper.

## Keybinds

| Keybind                 | Action                    |
| -----------             | ------------------------- |
| `Super + T`             | Terminal                  |
| `Super + Q`             | Close active window       |
| `Super + D`             | Application launcher      |
| `Super + I`             | Settings menu             |
| `Super + Space`         | Toggle floating window    |
| `Super + F`             | Toggle fullscreen         |
| `Super + 1, 2, 3..`     | Change workspaces         |
| `Super + Shift + 1, 2..`| Move window to workspace  |
| `Super + E`             | File manager              |
| `Super + B`             | Browser                   |
| `Super + V`             | Clipboard history         |
| `Super + O`             | Switch opacity            |
| `Super + W`             | Wallpaper picker          |

---
## Installation 

- First install git (run first command in a terminal).
- Run the next command and type your password when asked (continue until the installation is finished).
- After the installation is finished log out and back in or reboot. 

```bash
sudo pacman -S git   
```

```bash
git clone https://github.com/43PR/dotfiles.git 
cd dotfiles && chmod +x install.sh && ./install.sh
```

<details>
<summary><b>✧ Read getting started</b></summary>

<br>

**Basics**
- `Super` is the Windows key.
- Hover over the bar modules to see their shortcuts and drag them to any side of the screen.
- Open **Settings** with `Super + I`, or right-click the bar clock, then use search to find sections.
- Customize bar and experiment freely, there's reset buttons to restore a single value, a section or everything.
- To close some components use Esc key or toggle with the same keybind. 
- Check keybinds in **Settings → Keybinds**, to change a keybind click one and press the new keys.
- Switch workspace `Super + 1-9`. Floating window mode `Super + Space`.
- Move and resize windows with Super + left/right mouse drag.

**Wallpaper picker** 
- Download and move your wallpapers in `Pictures/Wallpapers/`.
- Right-click inside the wallpaper picker to customize it (same logic for lock screen and power menu).

<p align="center">
<ahref="https://discord.gg/j32UAE4WFP"><img src="https://img.shields.io/badge/MORE%20ON-DISCORD-7289a8?style=flat&logo=discord&logoColor=ffffff&labelColor=101418" height="24" alt="More on Discord"></a>
</p>

> [!note]
> **Do not move or delete the dotfiles repository after installation.**
>
> This setup uses **symbolic links (symlinks)** that point to files inside the cloned repository. If you move or delete the repository, those symlinks will break.
>
> If you relocate the repository, simply run:
>
> ```bash
> ./install.sh
> ```
>
> The installer will update the existing symlinks to point to the new location.
</details>



---

### Credits

**Wallpaper selector:** modified, originally built from the [hyprquickpaper](https://github.com/iamsurjog/hyprquickpaper) by iamsurjog.

**Banner artwork:** by cherry✟ ([@aletiune](https://x.com/aletiune)). 
