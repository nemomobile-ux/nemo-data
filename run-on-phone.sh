#!/bin/bash -x
# Copies the demo data to the phone and starts demo-phone.sh there.
# Usage: run-on-phone.sh HOST USER [STEP...]     Example: run-on-phone.sh 192.168.2.15 nemo
set -e
cd "$(dirname "$(realpath "$0")")" #"
host=$1
user=$2
shift 2

ssh "root@$host" mkdir -p /var/tmp/demo-phone
scp -r ./*.txt demo-phone.sh import-ics.qml demo-alarms.qml demo-favorites.qml demo-contacts.qml test-data.sh \
    addressbook-demo.vcf commhistory-demo.json photos documents videos "root@$host:/var/tmp/demo-phone/"
ssh "root@$host" bash /var/tmp/demo-phone/demo-phone.sh "$user" "$@"
