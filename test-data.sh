#!/bin/bash
# Fills the address book of the device user with invented test data. Runs ON the device as root.
# Needs nemo-qml-plugin-contacts-qt6-tools and addressbook-demo.vcf.
# Usage: test-data.sh USER ADDRESSBOOK.vcf
user=$1
vcf=$2
uid=$(id -u "$user")
# Own directory for the lock files of qtcontacts-sqlite: the ones in /tmp may belong to root
tmp=$(runuser -u "$user" -- mktemp -d /tmp/test-data.XXXXXX)

function as_user {
    runuser -u "$user" -- env HOME="/home/$user" XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" TMPDIR="$tmp" "$@"
}

cd "/home/$user" || exit 1
as_user vcardconverter "$vcf"

as_user vcardconverter -e "/home/$user/test-data-check.vcf" > /dev/null 2>&1
echo "contacts: $(grep -c '^BEGIN:VCARD' "/home/$user/test-data-check.vcf")"
rm -f "/home/$user/test-data-check.vcf"
rm -rf "$tmp"
