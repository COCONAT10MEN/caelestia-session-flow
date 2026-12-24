<div align="center">

<img src="assets/icon.svg" width="80" alt="Session Flow icon" />

# Session Flow

[![Caelestia KDE](https://img.shields.io/badge/Caelestia_KDE-3.0.0_tested-9bd0cc?style=for-the-badge&labelColor=101418)](https://github.com/caelestia-kde/caelestia)
[![KDE Plasma](https://img.shields.io/badge/Plasma_6.8-1D99F3?logo=kde&logoColor=white&style=for-the-badge&labelColor=101418)](https://kde.org/plasma-desktop)
[![Version](https://img.shields.io/badge/Version-1.1.1-9bd0cc?style=for-the-badge&labelColor=101418)](metadata.json)
[![License: MIT](https://img.shields.io/badge/License-MIT-9bd0cc?style=for-the-badge&labelColor=101418)](LICENSE)

</div>

> [!NOTE]
> **✅ Tested and working on Caelestia KDE 3.0.0** (Plasma 6.8.4, Wayland, CachyOS, NVIDIA). On 2.8 or older? Use [v1.0.0](https://github.com/COCONAT10MEN/caelestia-session-flow/releases/tag/v1.0.0).

Boot, login and desktop as one smooth [Caelestia KDE](https://github.com/caelestia-kde/caelestia)
animation. No black gaps, no stock login screen, no jumping between three different looks on
the way to your desktop.

[![From boot to the desktop](assets/media/boot-to-desktop.webp)](assets/media/session-flow-demo.mp4)

Click it for the full video.

## What it does

- **A boot splash that can't stutter.** At boot a faint grey outline of the Caelestia logo
  shows up and just sits there while the system loads.
- **Caelestia's logo fills it in.** Once everything's ready, Caelestia's own logo animation
  plays right over the outline, at your monitor's full refresh rate.
- **Your lock screen is your login screen.** The logo winds back and your wallpaper (video
  wallpapers too) opens up from the middle, with Caelestia's own clock. Press any key and the
  password card comes up.
- **The desktop builds itself back up.** After you unlock, the widgets and icons pop in
  first, then the frame grows in from the screen edges, then the bar slides out. Same thing
  every time you unlock, not just at boot.
- **Log out keeps your apps.** "Log out" in Caelestia's session menu locks instead, so you're
  back at the login screen with everything still open.

## Installation

**Requirements:** Arch-based system (CachyOS, Arch, EndeavourOS…), Plasma 6 on Wayland, SDDM,
Plymouth, Caelestia KDE 3.0.0 or newer. The installer pulls in everything it needs to build.

> [!WARNING]
> **This changes how your PC starts, and it ties you to KDE.** Your PC logs you into KDE
> automatically and starts it locked, so you unlock it with your password like waking it from
> sleep. Autologin only starts KDE; nothing opens up until you type your password. There's no
> login screen or session picker at boot anymore, so if you want GNOME, Hyprland or anything
> else, do a full log out (that brings SDDM back) or uninstall this first.
>
> It also changes system files: SDDM (autologin, Wayland), the boot splash (Plymouth, so your
> initramfs gets rebuilt), the lock screen's PAM file, a couple of small systemd services, and
> on systemd-boot with sdboot-manage a kernel option so your monitor starts at its real
> refresh rate. KDE's own splash screen gets set to None, since this replaces it. Everything it
> changes is backed up first, and the uninstaller puts it all back.

Heads up: like caelestia-window-frames, this one isn't just a Settings → Plugins plugin. Most
of it installs on your system.

### Easy install

Grab the zip from the [latest release](https://github.com/COCONAT10MEN/caelestia-session-flow/releases/latest),
unzip it and double-click **Install** inside (pick *Execute* if KDE asks). A terminal pops up,
shows you the warning above, and once you type `yes` it asks for your password and does the
rest. Reboot when it's done.

To remove it, double-click **Uninstall** in the same folder.

### Install from the terminal

The build pulls in `cmake`, `extra-cmake-modules`, `kwin` (with its development files),
`plymouth` and `inotify-tools`.

```bash
git clone https://github.com/COCONAT10MEN/caelestia-session-flow
cd caelestia-session-flow
./install.sh
```

`install.sh` builds the KWin effect and the little renderer for the boot splash picture, puts
the plugin into Caelestia (`~/.config/caelestia/plugins/caelestia-session-flow`), and installs
the system part with sudo. Reboot afterwards: KWin only loads the effect at login.

The repository is also a Caelestia plugin: installing it from *Settings → Plugins* with the URL
above gets you the lock screen and the desktop intro only. Run `./install.sh` for the boot part.

### Updating

```bash
cd caelestia-session-flow
git pull
./install.sh
```

Then reboot.

### Uninstalling

```bash
cd caelestia-session-flow
./uninstall.sh
```

Or, from anywhere:

```bash
bash ~/.config/caelestia/plugins/caelestia-session-flow/uninstall.sh
```

It turns autologin off, puts your old boot splash and KDE splash screen back, undoes its
changes to Caelestia and the lock screen, and removes the plugin folder. Then reboot and
you've got your normal login back.

## Configuring

Nothing to configure here: it follows Caelestia's own wallpaper, colours, clock and frame
settings.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| Can't get to your desktop after installing | Press Ctrl+Alt+F3, log in there and run `sudo /usr/lib/caelestia-session-flow/restore-stock.sh`, then reboot |
| No boot splash, just text or black | Your kernel command line needs `quiet splash` |
| Black flash between the boot splash and the lock screen | The KWin effect loads at login: reboot once after installing |
| Check what's patched | `python3 ~/.config/caelestia/plugins/caelestia-session-flow/patch.py status` |

## How it works

- **One compositor from boot to desktop.** SDDM logs you in automatically into a small
  "Plasma, starts locked" session, so KDE's own screen locker is the first thing you see. Its
  lock screen is swapped for Session Flow's (`lockscreen/`), with Caelestia's original kept
  next to it as a fallback.
- **The boot splash** (`system/plymouth/`) is a Plymouth script theme showing one still
  picture: the grey outline, rendered offline from the same QML the lock screen uses
  (`boot/BootFrame.qml`, `tools/qmlrender`). Plymouth draws in software and can't animate
  smoothly while the system starts, so nothing moves there. Plymouth stays up until KDE draws.
- **The KWin effect** (`kwin-effect/`) covers the gap between Plymouth and the lock screen
  with the same picture, so there's never a black frame. It also keeps the lock screen's last
  frame on screen while it dissolves away at unlock.
- **The fill waits for a quiet system.** The logo animation starts only once Caelestia's shell
  is up and the CPU has calmed down, so boot housekeeping can't make it stutter. The outline
  covers the wait.
- **The desktop intro** (`shell/`) is a small, clearly marked edit to Caelestia: while the
  screen is locked the frame, bar, icons and widgets are put away, and after unlocking they
  come back in order. Caelestia's plugin API has no hook for that, so `patch.py` re-applies
  the edits on every shell start and can undo them exactly.
- **No pointless redraws.** Caelestia's colour tool re-applied your colour scheme to KDE on
  every shell start, even when nothing changed, which froze the screen for a moment mid boot
  animation. Session Flow makes it skip that when the colours are the same.

## Repository layout

```
lockscreen/           the lock / login screen (QML)
shared/               the logo and clocks it shares with the boot splash
shell/                the desktop intro (Caelestia shell part)
kwin-effect/          the KWin effect (C++)
boot/, tools/         the boot splash picture and the renderer that draws it
system/               the system part: autologin session, Plymouth theme, services, undo script
main.qml, patch.py    the Caelestia plugin: keeps everything applied after Caelestia updates
install.sh            build and install everything
uninstall.sh          take it all out again
Install.desktop       double-click launchers (Uninstall.desktop too), open the scripts in a terminal
assets/               README artwork
```

## Credits

- [caelestia-kde](https://github.com/caelestia-kde/caelestia) by [ladybug-me](https://github.com/ladybug-me) and [0xSolanaceae](https://github.com/0xSolanaceae) - the shell this is built around; its logo and clocks are ported here (GPL-3.0)
- [kscreenlocker](https://invent.kde.org/plasma/kscreenlocker) and [KWin](https://invent.kde.org/plasma/kwin) by KDE - the screen locker and compositor this plugs into
- [Plymouth](https://gitlab.freedesktop.org/plymouth/plymouth) - the boot splash
- [COCONAT10MEN](https://github.com/COCONAT10MEN) - Session Flow

## License

MIT - see [LICENSE](LICENSE). Free for anyone to use, modify and redistribute, including
in other projects or commercial ones. If you use this as a base, please credit
[COCONAT10MEN](https://github.com/COCONAT10MEN) (keeping the LICENSE file's copyright
line does that).

The logo and the two clocks (`shared/CaelestiaLogo.qml`, `shared/ClockStacked.qml`,
`shared/ClockCompact.qml`) are ported from Caelestia KDE and stay under its GPL-3.0 license
(see [LICENSES/GPL-3.0.txt](LICENSES/GPL-3.0.txt)).
