#!/bin/bash
# Makes a Debian installer image with your choices already filled in.
# Write the result to a USB key (see the README), then start a computer from it.
#
#   bash build-usb.sh
#
# Doesn't touch any disks. It only makes a file: debian-setup.iso
set -euo pipefail

DEBIAN_VERSION=13
REPO_URL=https://github.com/FlannelAxis/UbuntuSetupScript
BRANCH=${BRANCH:-main}
IMAGES=https://cdimage.debian.org/debian-cd/current/amd64/iso-cd

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT=$REPO/debian-setup.iso

die() { echo "ERROR: $*" >&2; exit 1; }

missing=()
for tool in curl xorriso cpio gzip; do
	command -v $tool >/dev/null || missing+=("$tool")
done
[ ${#missing[@]} -eq 0 ] || die "Missing tools. Run: sudo apt install ${missing[*]}"

# The USB is no use if the script it downloads later isn't there
curl -fsSL "${REPO_URL/github.com/raw.githubusercontent.com}/$BRANCH/setup.sh" >/dev/null ||
	die "There's no setup.sh on the '$BRANCH' branch of $REPO_URL."

WORK=$(mktemp -d /var/tmp/build-usb.XXXXXX)
trap 'rm -rf "$WORK"' EXIT

# --- Get the official installer -------------------------------------------
curl -fsSL "$IMAGES/SHA512SUMS" -o "$WORK/SHA512SUMS"
line=$(grep -E " debian-$DEBIAN_VERSION\.[0-9.]+-amd64-netinst\.iso$" "$WORK/SHA512SUMS") ||
	die "Debian $DEBIAN_VERSION isn't the current release anymore. Update setup.sh and this script for the new one."
iso=${line##* }
if ! (cd "$REPO" && sha512sum --check --status <<<"$line" 2>/dev/null); then
	echo "Downloading $iso"
	curl -fL --retry 3 "$IMAGES/$iso" -o "$REPO/$iso"
	(cd "$REPO" && sha512sum --check --quiet <<<"$line") || die "The download is damaged. Try again."
fi

# --- Add our files to the installer ----------------------------------------
# The installer reads /preseed.cfg by itself. Its startup files are compressed
# archives, and the kernel lets us add another archive to the end.
mkdir -p "$WORK/add/finish-setup"
cp "$REPO/usb/preseed.cfg" "$WORK/add/"
cp "$REPO"/usb/{install.sh,finish-setup,finish-setup.desktop} "$WORK/add/finish-setup/"
sed -i "s|@REPO_URL@|$REPO_URL|; s|@BRANCH@|$BRANCH|" "$WORK/add/finish-setup/finish-setup"
(cd "$WORK/add" && find . -mindepth 1 | cpio --quiet -o -H newc -R 0:0 | gzip -9) >"$WORK/add.gz"

xorriso -osirrox on -indev "$REPO/$iso" -extract /md5sum.txt "$WORK/md5sum.txt" 2>/dev/null
chmod u+w "$WORK/md5sum.txt"
changes=()
for initrd in install.amd/initrd.gz install.amd/gtk/initrd.gz; do
	file=$WORK/${initrd//\//_}
	xorriso -osirrox on -indev "$REPO/$iso" -extract "/$initrd" "$file" 2>/dev/null
	chmod u+w "$file"
	cat "$WORK/add.gz" >>"$file"
	# Keep the installer's own "check the USB for errors" option working
	sum=$(md5sum <"$file")
	sed -i "s|^[0-9a-f]*  \./$initrd\$|${sum%% *}  ./$initrd|" "$WORK/md5sum.txt"
	changes+=(-map "$file" "/$initrd")
done
rm -f "$OUT"
xorriso -indev "$REPO/$iso" -outdev "$OUT" -boot_image any replay \
	"${changes[@]}" -map "$WORK/md5sum.txt" /md5sum.txt 2>"$WORK/xorriso.log" ||
	{ cat "$WORK/xorriso.log" >&2; die "Couldn't build the image."; }

echo "Done: $OUT"
