#!/bin/bash
# Fills the address book, messages and call history of the device user with invented test data. Runs ON the device as root.
# Needs nemo-qml-plugin-contacts-qt6-tools and libcommhistory-qt6-tools, and addressbook-demo.vcf.
# Usage: test-data.sh USER ADDRESSBOOK.vcf     Undo messages and calls: commhistory-tool deleteall -groups (as USER)
user=$1
vcf=$2
uid=$(id -u "$user")
# Own directory for the lock files of qtcontacts-sqlite: the ones in /tmp may belong to root
tmp=$(runuser -u "$user" -- mktemp -d /tmp/test-data.XXXXXX)
ring=/org/freedesktop/Telepathy/Account/ring/tel/account0

function as_user {
    runuser -u "$user" -- env HOME="/home/$user" XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" TMPDIR="$tmp" "$@"
}

# First phone number of a contact, without spaces
function number {
    awk -v name="FN:$1" '{ sub(/\r$/, "") } /^BEGIN:VCARD/ { found = 0 } $0 == name { found = 1 }
        found && /^TEL/ { sub(/^.*:/, ""); gsub(/ /, ""); print; exit }' "$vcf"
}

# message GROUP|new NAME in|out MINUTES_AGO TEXT: "new" starts a conversation and prints its id
function message {
    local when
    local group=(-group "$1")
    if [ "$1" = new ]; then
        group=(-newgroup)
    fi
    when=$(date -d "-$4 minutes" +%Y%m%d:%H:%M)
    as_user commhistory-tool add "${group[@]}" -sms "-$3" -startTime "$when" -endTime "$when" -text "$5" \
        $ring "$(number "$2")" 2> /dev/null | sed -n 's/^Added group //p'
}

cd "/home/$user" || exit 1
if [ -n "$(as_user commhistory-tool listgroups 2> /dev/null)" ]; then
    echo "There are messages already: nothing imported"
    exit 1
fi
as_user vcardconverter "$vcf"

aisha=$(message new "Aisha Rahman" in 2900 "Hi! Are you coming to the workshop on Saturday?")
message "$aisha" "Aisha Rahman" out 2880 "Yes, I'll be there at ten."
message "$aisha" "Aisha Rahman" in 2875 "Great, bring your PinePhone 📱"
oliver=$(message new "Oliver Smith" in 1500 "The package is at the reception.")
message "$oliver" "Oliver Smith" out 1490 "Thank you, I'll pick it up this afternoon."
nora=$(message new "Nora Kovač" out 300 "Příliš žluťoučký kůň úpěl ďábelské ódy.")
message "$nora" "Nora Kovač" in 290 "That is a long message to test how the bubble wraps its text. It has several sentences, some of them short. Others go on for a while, so that the text needs at least four lines on a narrow screen."
liam=$(message new "Liam Murphy" in 15 "Call me when you have a minute.")

as_user commhistory-tool addcall $ring "$(number "Liam Murphy")" missed
as_user commhistory-tool addcall $ring "$(number "Aisha Rahman")" dialed
as_user commhistory-tool addcall $ring "$(number "Oliver Smith")" received

as_user vcardconverter -e "/home/$user/test-data-check.vcf" > /dev/null 2>&1
echo "contacts: $(grep -c '^BEGIN:VCARD' "/home/$user/test-data-check.vcf")"
rm -f "/home/$user/test-data-check.vcf"
echo "conversations:"
as_user commhistory-tool listgroups 2> /dev/null
as_user commhistory-tool listcalls 2> /dev/null
rm -rf "$tmp"
