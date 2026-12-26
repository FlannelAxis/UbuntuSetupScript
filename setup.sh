#!/bin/bash
# Sets up a Debian 13 machine with KDE Plasma and a set of apps.
#
#   bash setup.sh                 run every section
#   bash setup.sh cad arduino     run only the named sections
#   bash setup.sh --list          list the sections
#
# Safe to re-run: anything already installed is skipped or updated.

# ---------------------------------------------------------------------------
# What to install. Put a # in front of a line to leave it out for good.
# ---------------------------------------------------------------------------
SECTIONS=(
	kde            # KDE Plasma desktop, Kate, KRecorder
	dev            # git, compilers, Python, Node, Docker, GitHub Desktop
	browser        # Google Chrome
	claude         # Claude desktop app
	internet       # Discord, Waterfox
	cad            # FreeCAD, Blender, MeshLab, F3D, 3D mouse support
	cura           # Cura 3D print slicer
	prusaslicer    # PrusaSlicer 3D print slicer
	arduino        # Arduino IDE 2, ESP exception decoder, serial port access
	media          # Inkscape, Krita, OBS, OpenShot, ffmpeg
	photo          # Darktable, RawTherapee, GIMP, Pinta, Hugin, G'MIC, gphoto2
	astronomy      # Siril, KStars
	steam          # Steam
	speech         # Speech Note (Flatpak, large download)
	robotics       # BowlerLauncher, CaDoodle
	eclipse        # CommonWealth Robotics build of Eclipse
	maps           # QGIS
	math           # GNU Octave
	latex          # TeXstudio
	godot          # Godot 3
	scenebuilder   # JavaFX SceneBuilder
	sleep          # laptops: closing the lid sleeps, then powers off fully
	cleanup        # remove ModemManager and brltty (keep this last)
)

# How long a laptop sleeps on battery before it saves everything to disk and
# powers off. Waking is instant before this, and takes about a boot after it.
HIBERNATE_AFTER=60min

# Versions of the apps that don't come from a package repository.
CURA_VERSION=5.14.1
ARDUINO_VERSION=2.3.11
ESP_DECODER_VERSION=1.1.1   # 2.x is for VS Code only and can break the Arduino IDE
GITHUB_DESKTOP_VERSION=3.4.13-linux1
SCENEBUILDER_VERSION=27.0.0
ECLIPSE_VERSION=0.1.1

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GITHUB=https://github.com

say() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

apt_get() { sudo DEBIAN_FRONTEND=noninteractive apt-get -y "$@"; }

is_installed() { [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" = installed ]; }

# download URL FILE
download() {
	echo "Downloading $1"
	curl --fail --location --retry 3 --silent --show-error --output "$2" "$1"
}

# install_deb URL: download a .deb and install it along with its dependencies
install_deb() {
	download "$1" "$WORK/package.deb"
	apt_get install "$WORK/package.deb"
}

# install_flathub ID...: install or update apps from Flathub, which often has much
# newer versions than Debian does
install_flathub() {
	apt_get install flatpak
	# Lets KDE's Discover app show and update Flatpak apps
	if is_installed plasma-discover; then apt_get install plasma-discover-backend-flatpak; fi
	sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
	sudo flatpak install --system --noninteractive --or-update flathub "$@"
}

# install_appimage ID VERSION NAME CATEGORIES URL
# Installs to /opt/ID, and takes the icon from inside the AppImage.
install_appimage() {
	local id=$1 version=$2 name=$3 categories=$4 url=$5 icon
	if [ "$(cat "/opt/$id/version" 2>/dev/null)" = "$version" ]; then
		echo "$name $version is already installed"
		return
	fi
	download "$url" "$WORK/$id.AppImage"
	chmod +x "$WORK/$id.AppImage"
	(cd "$WORK" && "./$id.AppImage" --appimage-extract '*.png' >/dev/null)
	icon=$(find "$WORK/squashfs-root" -maxdepth 1 -name '*.png' | head -n 1)
	[ -n "$icon" ] || { echo "No icon found in $name" >&2; return 1; }
	# Some apps only have a link here, pointing to the real icon deeper inside
	if [ -L "$icon" ]; then
		(cd "$WORK" && "./$id.AppImage" --appimage-extract "$(readlink "$icon")" >/dev/null)
	fi

	sudo install -D -m 755 "$WORK/$id.AppImage" "/opt/$id/$id.AppImage"
	sudo install -D -m 644 "$icon" "/opt/$id/icon.png"
	sudo ln -sf "/opt/$id/$id.AppImage" "/usr/local/bin/$id"
	cat > "$WORK/$id.desktop" <<-EOF
		[Desktop Entry]
		Type=Application
		Name=$name
		Exec=/opt/$id/$id.AppImage %F
		Icon=/opt/$id/icon.png
		Terminal=false
		Categories=$categories
	EOF
	sudo desktop-file-install "$WORK/$id.desktop"
	echo "$version" | sudo tee "/opt/$id/version" >/dev/null
}

# ---------------------------------------------------------------------------
# Sections
# ---------------------------------------------------------------------------
base() {
	apt_get update
	apt_get upgrade
	# libfuse2t64 is what AppImages need to run
	apt_get install ca-certificates curl wget desktop-file-utils libfuse2t64 \
		xdg-utils net-tools mesa-utils
	# Some of the downloaded packages fail to install if these don't exist
	sudo mkdir -p /etc/xdg/menus /usr/share/desktop-directories
}

install_kde() {
	if ! is_installed plasma-desktop; then
		# If another desktop is already here, use KDE's login screen from now on
		echo "sddm shared/default-x-display-manager select sddm" | sudo debconf-set-selections
		apt_get install task-kde-desktop sddm
	fi
	apt_get install kate krecorder
}

install_dev() {
	apt_get install git build-essential python3-pip python3-venv nodejs npm \
		cmake autoconf libtool docker.io docker-cli docker-compose docker-buildx
	if [ "$(dpkg-query -W -f='${Version}' github-desktop 2>/dev/null)" != "$GITHUB_DESKTOP_VERSION" ]; then
		install_deb "$GITHUB/shiftkey/desktop/releases/download/release-$GITHUB_DESKTOP_VERSION/GitHubDesktop-linux-amd64-$GITHUB_DESKTOP_VERSION.deb"
	fi
}

install_browser() {
	# This package also adds Google's repository, so Chrome updates with the system
	is_installed google-chrome-stable ||
		install_deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
}

install_claude() {
	local key=/usr/share/keyrings/claude-desktop-archive-keyring.asc
	apt_get install gnupg
	download https://downloads.claude.ai/claude-desktop/key.asc "$WORK/key.asc"
	# Fingerprint from https://code.claude.com/docs/en/desktop-linux
	gpg --show-keys --with-colons "$WORK/key.asc" | grep -q '^fpr:*31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE:' ||
		{ echo "Claude's signing key isn't the expected one" >&2; return 1; }
	sudo install -m 644 "$WORK/key.asc" "$key"
	echo "deb [arch=amd64,arm64 signed-by=$key] https://downloads.claude.ai/claude-desktop/apt/stable stable main" |
		sudo tee /etc/apt/sources.list.d/claude-desktop.list >/dev/null
	apt_get update
	apt_get install claude-desktop
	# Claude's Cowork feature runs in a virtual machine, which needs this
	sudo usermod -aG kvm "$USER_NAME"
}

install_internet() {
	install_flathub com.discordapp.Discord net.waterfox.waterfox
}

install_cad() {
	apt_get install f3d spacenavd
	install_flathub org.freecad.FreeCAD org.blender.Blender net.meshlab.MeshLab
}

install_prusaslicer() {
	install_flathub com.prusa3d.PrusaSlicer
}

install_cura() {
	install_appimage cura "$CURA_VERSION" "UltiMaker Cura" "Graphics;3DGraphics;" \
		"$GITHUB/Ultimaker/Cura/releases/download/$CURA_VERSION/UltiMaker-Cura-$CURA_VERSION-linux-X64.AppImage"
	# Starting preferences. Never overwrites an existing Cura setup.
	if [ ! -e "$HOME/.config/cura" ]; then
		mkdir -p "$HOME/.config"
		cp -r "$REPO/.config/cura" "$HOME/.config/cura"
	fi
}

install_arduino() {
	apt_get install python3-serial
	install_appimage arduino-ide "$ARDUINO_VERSION" "Arduino IDE 2" "Development;Electronics;" \
		"https://downloads.arduino.cc/arduino-ide/arduino-ide_${ARDUINO_VERSION}_Linux_64bit.AppImage"

	local plugins=$HOME/.arduinoIDE/plugins
	local vsix=esp-exception-decoder-$ESP_DECODER_VERSION.vsix
	if [ ! -e "$plugins/$vsix" ]; then
		download "$GITHUB/dankeboy36/esp-exception-decoder/releases/download/$ESP_DECODER_VERSION/$vsix" "$WORK/$vsix"
		mkdir -p "$plugins"
		rm -f "$plugins"/esp-exception-decoder-*.vsix
		cp "$WORK/$vsix" "$plugins/"
	fi

	# Lets you upload to boards over USB. Takes effect at the next login.
	sudo usermod -aG dialout "$USER_NAME"
}

install_media() {
	apt_get install inkscape krita obs-studio openshot-qt ffmpeg
}

install_photo() {
	apt_get install rawtherapee hugin gmic gphoto2
	install_flathub org.darktable.Darktable com.github.PintaProject.Pinta org.gimp.GIMP
	# G'MIC inside GIMP, under Filters. The 3 is for GIMP 3.
	install_flathub org.gimp.GIMP.Plugin.GMic//3
}

install_astronomy() {
	install_flathub org.siril.Siril org.kde.kstars
}

install_steam() {
	# Steam is 32-bit, and is in Debian's "contrib" area, which is off by default
	sudo dpkg --add-architecture i386
	local file
	for file in /etc/apt/sources.list /etc/apt/sources.list.d/*; do
		grep -qs 'debian\.org' "$file" || continue
		# Handles both formats: "deb http://... main" and "Components: main"
		sudo sed -i -E '/^(deb.*debian\.org|Components:)/{/ contrib/!s/ main( |$)/ main contrib\1/}' "$file"
	done
	apt_get update
	apt_get install steam-installer mesa-vulkan-drivers mesa-vulkan-drivers:i386
}

install_speech() {
	install_flathub net.mkiol.SpeechNote
}

install_robotics() {
	is_installed bowlerlauncher ||
		install_deb "$GITHUB/CommonWealthRobotics/HatRack/releases/latest/download/BowlerLauncher-Linux-x86_64.deb"
	is_installed cadoodle ||
		install_deb "$GITHUB/CommonWealthRobotics/CaDoodle/releases/latest/download/CaDoodle-Linux-x86_64.deb"
}

install_eclipse() {
	local dir=$HOME/bin/eclipse
	if [ ! -x "$dir/eclipse" ]; then
		download "$GITHUB/CommonWealthRobotics/ExternalEditorsBowlerStudio/releases/download/$ECLIPSE_VERSION/Eclipse-Groovy-Linux-x86_64.tar.gz" "$WORK/eclipse.tar.gz"
		mkdir -p "$dir"
		tar -xzf "$WORK/eclipse.tar.gz" -C "$dir"
	fi
	cat > "$WORK/eclipse-bowler.desktop" <<-EOF
		[Desktop Entry]
		Type=Application
		Name=Eclipse (CommonWealth Robotics)
		Exec=$dir/eclipse
		Icon=$dir/icon.xpm
		Terminal=false
		Categories=Development;IDE;
	EOF
	desktop-file-install --dir="$HOME/.local/share/applications" "$WORK/eclipse-bowler.desktop"
}

install_maps() {
	apt_get install qgis qgis-plugin-grass
}

install_math() {
	apt_get install octave
}

install_latex() {
	apt_get install texstudio
}

install_godot() {
	apt_get install godot3
}

install_scenebuilder() {
	[ "$(dpkg-query -W -f='${Version}' scenebuilder 2>/dev/null)" = "$SCENEBUILDER_VERSION" ] && return
	download "$GITHUB/gluonhq/scenebuilder/releases/download/$SCENEBUILDER_VERSION/SceneBuilder-$SCENEBUILDER_VERSION.deb" "$WORK/original.deb"
	# The package asks for Ubuntu's name for libjpeg-turbo. Swap in Debian's name.
	dpkg-deb -R "$WORK/original.deb" "$WORK/scenebuilder"
	sed -i '/^Depends:/s/libjpeg-turbo8/libjpeg62-turbo/' "$WORK/scenebuilder/DEBIAN/control"
	dpkg-deb --root-owner-group -b "$WORK/scenebuilder" "$WORK/scenebuilder.deb"
	apt_get install "$WORK/scenebuilder.deb"
}

# Makes sure there is somewhere to save the contents of memory, and that the next
# boot knows where to find it. Uses a big enough swap partition if there is one,
# and otherwise makes a swap file.
setup_hibernation() {
	local file=/hibernate.swap ram_kb free_kb uuid resume
	ram_kb=$(awk '/^MemTotal/ {print $2}' /proc/meminfo)

	local device
	device=$(awk -v need="$ram_kb" \
		'$2 == "partition" && $1 !~ /zram/ && $3 >= need {print $1; exit}' /proc/swaps)
	if [ -n "$device" ]; then
		uuid=$(sudo blkid -s UUID -o value "$device")
		resume="resume=UUID=$uuid"
	else
		if [ "$(findmnt -no FSTYPE /)" != ext4 ]; then
			echo "Hibernation needs an ext4 system disk or a swap partition at least as big as RAM." >&2
			return 1
		fi
		# Make the file, or remake it if RAM has been added since
		if [ "$(stat -c %s $file 2>/dev/null || echo 0)" -lt $((ram_kb * 1024)) ]; then
			free_kb=$(df --output=avail / | tail -n 1)
			if [ "$free_kb" -lt $((ram_kb + 10 * 1024 * 1024)) ]; then
				echo "Not enough free disk space for a swap file the size of RAM." >&2
				return 1
			fi
			if grep -q "^$file " /proc/swaps; then sudo swapoff $file; fi
			sudo rm -f $file
			sudo fallocate -l $((ram_kb + 1024))K $file
			sudo chmod 600 $file
			sudo mkswap $file
		fi
		grep -q "^$file " /etc/fstab || echo "$file none swap sw 0 0" | sudo tee -a /etc/fstab >/dev/null
		grep -q "^$file " /proc/swaps || sudo swapon $file
		uuid=$(findmnt -no UUID /)
		resume="resume=UUID=$uuid resume_offset=$(sudo filefrag -v $file | awk '$1 == "0:" {sub(/\.\..*/, "", $4); print $4}')"
	fi

	sudo mkdir -p /etc/default/grub.d
	echo "GRUB_CMDLINE_LINUX_DEFAULT=\"\$GRUB_CMDLINE_LINUX_DEFAULT $resume\"" |
		sudo tee /etc/default/grub.d/hibernate.cfg >/dev/null
	sudo update-grub
}

install_sleep() {
	case "$(hostnamectl chassis)" in
	laptop | convertible | tablet) ;;
	*)
		echo "Not a laptop, so there's nothing to set up: Sleep already works in KDE."
		return
		;;
	esac

	# With Secure Boot on, Debian's kernel refuses to hibernate
	if sudo grep -qsE '\[(integrity|confidentiality)\]' /sys/kernel/security/lockdown; then
		echo "Secure Boot is on, which blocks hibernation. Turn it off in the BIOS, then run: bash setup.sh sleep" >&2
		echo "Until then, closing the lid uses normal sleep, which slowly drains the battery." >&2
		return 1
	fi

	setup_hibernation

	sudo mkdir -p /etc/systemd/sleep.conf.d /etc/systemd/system/systemd-suspend.service.d
	sudo tee /etc/systemd/sleep.conf.d/hibernate-after.conf >/dev/null <<-EOF
		[Sleep]
		HibernateDelaySec=$HIBERNATE_AFTER
		HibernateOnACPower=no
	EOF
	# Every way of sleeping (lid, menu, power button, login screen, idle) runs
	# systemd-suspend.service, so changing it here covers them all.
	sudo tee /usr/local/sbin/laptop-sleep >/dev/null <<-'EOF'
		#!/bin/sh
		# Installed by setup.sh. Sleeps, then hibernates after HibernateDelaySec.
		start=$(date +%s)

		# Hibernation can be unavailable, for example if Secure Boot is turned back on
		if ! busctl call org.freedesktop.login1 /org/freedesktop/login1 \
			org.freedesktop.login1.Manager CanSuspendThenHibernate | grep -q yes; then
			exec /usr/lib/systemd/systemd-sleep suspend
		fi
		/usr/lib/systemd/systemd-sleep suspend-then-hibernate || exit
		sleep 3

		# Hibernated and started up again: all done
		journalctl -k -S "@$start" | grep -q 'hibernation entry' && exit

		# If it woke from sleep on battery with the lid still shut, nobody did that on
		# purpose. It happens when the timer fires a moment early. Don't sit there draining.
		if grep -qs closed /proc/acpi/button/lid/*/state && ! systemd-ac-power; then
			exec /usr/lib/systemd/systemd-sleep hibernate
		fi
	EOF
	sudo chmod 755 /usr/local/sbin/laptop-sleep
	sudo tee /etc/systemd/system/systemd-suspend.service.d/hibernate-after.conf >/dev/null <<-EOF
		[Service]
		ExecStart=
		ExecStart=/usr/local/sbin/laptop-sleep
	EOF
	sudo systemctl daemon-reload
}

install_cleanup() {
	# Both can grab USB serial devices, which gets in the way of Arduino-type boards.
	# ModemManager is only needed for cellular modems, brltty for braille displays.
	apt_get purge modemmanager brltty
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

# Runs one section in its own shell, stopping that section at its first error.
# Don't call this from an "if" or with "||": bash would then ignore the set -e.
run_section() {
	(
		set -e
		# Not /tmp, which Debian 13 keeps in memory: some downloads are large
		WORK=$(mktemp -d /var/tmp/setup.XXXXXX)
		trap 'rm -rf "$WORK"' EXIT
		# apt's download user has to be able to read local .deb files
		chmod 755 "$WORK"
		"$1"
	)
}

main() {
	if [ "${1:-}" = --list ]; then
		printf '%s\n' "${SECTIONS[@]}"
		exit
	fi

	local name failed=()
	for name in "$@"; do
		declare -F "install_$name" >/dev/null || die "Unknown section '$name'. Try: bash setup.sh --list"
	done
	[ $# -eq 0 ] || SECTIONS=("$@")

	# shellcheck source=/dev/null
	. /etc/os-release
	[ "${ID:-}" = debian ] || die "This script is for Debian, and this is ${PRETTY_NAME:-something else}."
	[ "${VERSION_CODENAME:-}" = trixie ] ||
		echo "WARNING: written for Debian 13 (trixie), and this is ${PRETTY_NAME:-unknown}. Some steps may fail."
	[ "$(dpkg --print-architecture)" = amd64 ] || die "This script needs a 64-bit Intel/AMD machine."
	[ "$(id -u)" -ne 0 ] || die "Run this as your normal user, not as root or with sudo."
	USER_NAME=$(id -un)
	sudo true ||
		die "Your user can't use sudo. Run: su -c '/usr/sbin/usermod -aG sudo $USER_NAME' (install sudo first if it's missing), then restart."

	# Keep sudo from asking for the password again during long downloads
	while sleep 50; do sudo -n true; done 2>/dev/null &
	trap "kill $! 2>/dev/null" EXIT

	say "base"
	run_section base
	[ $? -eq 0 ] || die "Basic setup failed, so nothing else was installed. See the messages above."

	for name in "${SECTIONS[@]}"; do
		say "$name"
		run_section "install_$name"
		[ $? -eq 0 ] || failed+=("$name")
	done

	if [ ${#failed[@]} -gt 0 ]; then
		say "Finished, but these sections failed: ${failed[*]}"
		echo "Scroll up for the errors. To try them again: bash setup.sh ${failed[*]}"
		exit 1
	fi
	say "All done. Restart to finish."
}

# On one line so that updating this file during a run can't affect that run
main "$@"; exit
