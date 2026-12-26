# Setup Script

Sets up a Debian 13 (trixie) machine with KDE Plasma and a set of design, electronics, media and development apps.

## 1. Install Debian

- Select **KDE Plasma** when the installer asks for a desktop environment. If you choose a different desktop or none, the script installs KDE.
- Leave the **root password blank**, so your own user gets `sudo` access.
- On a laptop, turn off **Secure Boot** in the BIOS. Debian can't hibernate while it's on. You don't need a special swap partition.

## 2. Run the script

Run it as your normal user, not as root:

```
sudo apt -y install git
git clone https://github.com/FlannelAxis/UbuntuSetupScript/
cd UbuntuSetupScript
bash setup.sh
```

Restart when it finishes.

If a section fails, the rest still install, and the script lists what failed at the end. It's safe to run again.

## Choosing what to install

To leave something out, put a `#` in front of it in the `SECTIONS` list at the top of `setup.sh`. App versions are set just below that list.

To run only some sections:

```
bash setup.sh cad arduino
```

| Section | Installs |
|---|---|
| `kde` | KDE Plasma, Kate, KRecorder |
| `dev` | git, compilers, CMake, Python, Node, Docker, GitHub Desktop |
| `browser` | Google Chrome |
| `claude` | Claude desktop app |
| `internet` | Discord*, Waterfox* |
| `cad` | FreeCAD*, Blender*, MeshLab*, F3D, 3D mouse support |
| `cura` | Cura, set to show all print settings |
| `prusaslicer` | PrusaSlicer* |
| `arduino` | Arduino IDE 2, ESP exception decoder, permission to use serial ports |
| `media` | Inkscape, Krita, OBS Studio, OpenShot, ffmpeg |
| `photo` | Darktable*, GIMP* with the G'MIC plugin, Pinta*, RawTherapee, Hugin, gphoto2 |
| `astronomy` | Siril*, KStars* |
| `steam` | Steam |
| `speech` | Speech Note* |
| `robotics` | BowlerLauncher, CaDoodle |
| `eclipse` | CommonWealth Robotics build of Eclipse |
| `maps` | QGIS |
| `math` | GNU Octave |
| `latex` | TeXstudio |
| `godot` | Godot 3 |
| `scenebuilder` | JavaFX SceneBuilder |
| `sleep` | Laptop sleep that ends in a full power-off (see below) |
| `cleanup` | Removes ModemManager and brltty, which can interfere with USB serial boards |

\* Comes from Flathub, which has newer versions than Debian.

To update everything, use **Discover**, or run:

```
sudo apt update && sudo apt upgrade
flatpak update
```

That doesn't cover Cura, Arduino IDE, GitHub Desktop or SceneBuilder. For those, change the version near the top of `setup.sh` and run it again. BowlerLauncher, CaDoodle and Eclipse have to be updated by hand.

ModemManager is needed for cellular modems, and brltty for braille displays. Leave out `cleanup` if you use either one.

## Sleep

**Laptops:** closing the lid puts the laptop to sleep. After an hour on battery, it saves everything to disk and powers off completely. Opening it within the hour wakes it instantly. After that, press the power button and it starts up with everything still open. To change the hour, edit `HIBERNATE_AFTER` in `setup.sh`.

- While plugged in, it stays in normal sleep.
- With an external monitor connected, KDE ignores the lid. You can change that in System Settings > Power Management.
- This needs free disk space equal to your RAM plus 10 GB. If you add RAM, run `bash setup.sh sleep` again.

**Desktops:** Sleep in the KDE menu works like it does in Windows, so the script changes nothing.
