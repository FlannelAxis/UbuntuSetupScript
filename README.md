# Setup Script

Sets up a Debian 13 (trixie) machine with KDE Plasma and a set of design, electronics, media and development apps.

## 1. Install Debian

- Select **KDE Plasma** when the installer asks for a desktop environment. If you choose a different desktop or none, the script installs KDE.
- Leave the **root password blank**, so your own user gets `sudo` access.
- For hibernation, create a swap partition about 5% larger than your RAM. The script doesn't set this up.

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
| `dev` | git, compilers, Python, Node, Docker, GitHub Desktop |
| `browser` | Google Chrome |
| `cad` | FreeCAD, Blender, MeshLab, F3D |
| `cura` | Cura, set to show all print settings |
| `arduino` | Arduino IDE 2, ESP exception decoder, permission to use serial ports |
| `media` | Inkscape, Krita, OBS Studio, OpenShot, ffmpeg |
| `speech` | Speech Note |
| `robotics` | BowlerLauncher, CaDoodle |
| `eclipse` | CommonWealth Robotics build of Eclipse |
| `latex` | TeXstudio |
| `godot` | Godot 3 |
| `scenebuilder` | JavaFX SceneBuilder |
| `cleanup` | Removes ModemManager and brltty, which can interfere with USB serial boards |

ModemManager is needed for cellular modems, and brltty for braille displays. Leave out `cleanup` if you use either one.
