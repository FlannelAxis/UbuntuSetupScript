#!/bin/sh
# Runs inside the Debian installer, right before it restarts the computer.
# The new system is mounted at /target.
set -e
cd /finish-setup

mkdir -p /target/usr/local/bin /target/usr/share/applications
cp finish-setup /target/usr/local/bin/finish-setup
chmod 755 /target/usr/local/bin/finish-setup
cp finish-setup.desktop /target/usr/share/applications/finish-setup.desktop

# Put it on the desktop of the user the installer just made
for home in /target/home/*; do
	[ -d "$home" ] || continue
	user=${home##*/}
	in-target install -d -o "$user" -g "$user" "/home/$user/Desktop"
	in-target install -m 755 -o "$user" -g "$user" \
		/usr/share/applications/finish-setup.desktop "/home/$user/Desktop/finish-setup.desktop"
done
