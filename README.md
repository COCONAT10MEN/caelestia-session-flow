# Session Flow

✅ Tested and working on Caelestia KDE 2.7.6 (KDE Plasma 6.8, CachyOS, NVIDIA)

Your PC's boot, login and desktop as one smooth Caelestia animation. No black gaps, no stock login screen, no jumping between three different looks.

[![Session Flow demo](media/preview.webp)](media/session-flow-demo.mp4)

*Click it for the full video.*

What you get:

- At boot a faint grey outline of the Caelestia logo shows up and just sits there while the system loads (a still picture can't stutter).
- Once things are ready, Caelestia's logo animation plays right over it and fills it in.
- The logo winds back and your wallpaper opens up from the middle into the lock screen, with Caelestia's own clock.
- Press any key and the password card comes up. Type your password and the lock screen falls away.
- Then your desktop builds itself back up: widgets and icons pop in first, then the frame grows in from the edges, then the bar slides out.

Same thing every time you unlock, not just at boot.

## Read this before installing

This changes how your PC starts, so here's the honest version:

- **Your lock screen becomes your login screen.** The PC logs you into KDE automatically and starts it locked, so you unlock it with your password like waking it from sleep. Autologin only starts KDE. Nothing opens up until you type your password.
- **It locks you into KDE Plasma + Caelestia.** There's no login screen or session picker at boot anymore. If you want GNOME, Hyprland or anything else, do a full log out (that brings SDDM back) or uninstall this first.
- **"Log out" in Caelestia's session menu locks instead**, and your apps stay open.
- **It touches system files** (that's why it asks for sudo): SDDM (autologin and Wayland), the boot splash (Plymouth, so your initramfs gets rebuilt), the lock screen's PAM file, a couple of small systemd services, and on systemd-boot with sdboot-manage a kernel option so your monitor starts at its real refresh rate. KDE's own splash screen gets set to None, since this replaces it.
- Everything it changes gets backed up first, and the uninstaller puts it all back.
- I've only tested it on CachyOS with an NVIDIA card. Other Arch-based setups should be fine. Other distros, no promises.

## Install

1. Grab `Session-Flow-1.0.0-unzip-me.zip` from [Releases](https://github.com/COCONAT10MEN/caelestia-session-flow/releases/latest) and unzip it.
2. Double-click **Install (double-click me)**.
3. Read the heads-up, type `yes`, and type your password when it asks for sudo.
4. Reboot.

Or from a terminal:

```bash
git clone https://github.com/COCONAT10MEN/caelestia-session-flow
bash caelestia-session-flow/install.sh
```

The installer builds a small KWin effect, so it needs `cmake`, `extra-cmake-modules` and a compiler. On Arch it installs whatever's missing for you.

Pasting the repo link into Caelestia's Settings → Plugins only gets you the lock screen and the desktop intro, not the boot part. Use the installer for the whole thing.

## Uninstall

```bash
bash ~/.config/caelestia/plugins/caelestia-session-flow/uninstall.sh
```

Then reboot and you've got your normal login back.

## If something goes wrong

If you can't get to your desktop, press Ctrl+Alt+F3, log in there and run:

```bash
sudo /usr/lib/caelestia-session-flow/restore-stock.sh
```

That undoes the system part (autologin, boot splash and the rest). Reboot and you're back to your old login screen.

## Needs

- Caelestia KDE on KDE Plasma 6 (Wayland)
- SDDM, Plymouth, systemd
- `inotify-tools`, plus the build stuff above (the installer handles it on Arch)

## License

MIT. Free to use, change and share, even in your own projects. If you build on it, a credit to [COCONAT10MEN](https://github.com/COCONAT10MEN) is all I ask.

The logo and the two clocks (`shared/CaelestiaLogo.qml`, `shared/ClockStacked.qml`, `shared/ClockCompact.qml`) are ported from [Caelestia KDE](https://github.com/caelestia-kde/caelestia) and stay under its GPL-3.0 license.
