#!/bin/bash
# Prepares a phone for a demo: packages, contacts, messages, calls, calendar, photos and music. Runs ON the phone as root.
# What is there already stays, so the script can run again. Start it from the computer with run-on-phone.sh.
# Usage: demo-phone.sh USER [STEP...]     Steps: packages contacts calendar photos music (default: all)
cd "$(dirname "$(realpath "$0")")" || exit 1 #"
user=$1
shift
steps=${*:-packages contacts calendar photos music}
uid=$(id -u "$user") || exit 1
home=$(getent passwd "$user" | cut -d: -f6)
apps_repo=https://download.opensuse.org/repositories/devel:/NemoMobile:/sailfishos-apps/openSUSE_Tumbleweed/
failed=

function as_user {
    runuser -u "$user" -- env HOME="$home" XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" "$@"
}

# download URL FILE: an interrupted download leaves no half of a file
function download {
    if [ -e "$2" ]; then
        return
    fi
    echo "Downloading $(basename "$2")"
    if curl --fail --silent --show-error --location --retry 2 --user-agent "nemo-demo-phone/1.0" \
            --output "$2.part" "$1"; then
        mv "$2.part" "$2"
        chown "$user:" "$2"
    else
        rm -f "$2.part"
        failed="$failed $(basename "$2")"
    fi
}

function packages {
    if ! zypper lr sailfishos-apps > /dev/null 2>&1 \
            && curl --fail --silent --head --location --output /dev/null "${apps_repo}repodata/repomd.xml"; then
        zypper --non-interactive addrepo --refresh "$apps_repo" sailfishos-apps
        zypper --non-interactive --gpg-auto-import-keys refresh sailfishos-apps
    fi
    for package in $(grep -v "^#" packages.txt); do
        if ! rpm -q "$package" > /dev/null; then
            zypper --non-interactive install --no-recommends "$package" || failed="$failed $package"
        fi
    done
}

function contacts {
    local check
    check=$(as_user mktemp /tmp/demo-contacts.XXXXXX)
    as_user vcardconverter --export "$check" > /dev/null 2>&1
    if grep -q "^FN:Aisha Rahman" "$check"; then
        echo "The demo contacts are there already"
    else
        bash ./test-data.sh "$user" "$PWD/addressbook-demo.vcf" || failed="$failed contacts"
    fi
    rm -f "$check"
}

# event DAY START END TITLE LOCATION LATITUDE LONGITUDE: DAY is "today" or days from the Monday of this week, so that the
# week view shows events on every weekday
function event {
    local day=today
    if [ "$1" != today ]; then
        day="$(date -d "-$(($(date +%u) - 1)) days" +%F) +$1 days"
    fi
    day=$(date -d "$day" +%Y%m%d)
    printf '%s\r\n' "BEGIN:VEVENT" "UID:nemo-demo-$day-$2" "DTSTAMP:$(date -u +%Y%m%dT%H%M%SZ)" "SUMMARY:$4" \
        "DTSTART:${day}T${2}00" "DTEND:${day}T${3}00" "LOCATION:$5" "GEO:$6;$7" "END:VEVENT"
}

function calendar {
    local config=$home/.config/calindorirc
    local file
    file=$(sed -n '/^\[personal\]/,/^\[/s/^file=//p' "$config" 2> /dev/null)
    if grep -q "^BEGIN:VEVENT" "$file" 2> /dev/null; then
        echo "The calendar has events already"
        return
    fi
    if pgrep -u "$user" -x calindori > /dev/null; then
        echo "Close the calendar first: it would overwrite the new events"
        failed="$failed calendar"
        return
    fi
    if [ -z "$file" ]; then
        file=$home/.local/share/calindori/calindori_personal.ics
        as_user mkdir -p "$(dirname "$file")" "$home/.config"
        printf '[general]\nactiveCalendar=personal\ncalendars=personal\n\n[personal]\nfile=%s\n' "$file" > "$config"
        chown "$user:" "$config"
    fi
    {
        printf '%s\r\n' "BEGIN:VCALENDAR" "PRODID:-//Nemo Mobile//demo-phone//EN" "VERSION:2.0"
        event today 0930 1000 "Stand-up meeting" "Old Town Square\\, Prague" 50.0875 14.4213
        event today 1230 1330 "Release planning" "Café Savoy\\, Prague" 50.0808 14.4072
        event today 1800 1930 "Customer presentation" "Letná Park\\, Prague" 50.0958 14.4200
        event 0 1000 1130 "Nemo Mobile demo" "Brno University of Technology\\, Brno" 49.2266 16.5967
        event 1 1500 1600 "Design review" "Station F\\, Paris" 48.8344 2.3710
        event 2 0900 1700 "Open source conference" "Javits Center\\, New York" 40.7579 -73.9980
        event 3 1900 2200 "Company evening" "Prague Castle\\, Prague" 50.0911 14.4016
        event 5 0700 1200 "Train to Vienna" "Brno main station" 49.1907 16.6128
        event 5 1400 1600 "Project workshop" "Albertina\\, Vienna" 48.2046 16.3684
        event 8 1100 1200 "Call with Oliver" "Online" 51.5074 -0.1278
        event 9 1000 1200 "Meeting with the Auckland team" "Sky Tower\\, Auckland" -36.8485 174.7622
        event 11 1400 1600 "Product launch" "Musée d'Orsay\\, Paris" 48.8600 2.3266
        printf '%s\r\n' "END:VCALENDAR"
    } > "$file"
    chown "$user:" "$file"
    echo "events: $(grep -c "^BEGIN:VEVENT" "$file")"
}

function photos {
    local folder=$home/Pictures/Demo
    as_user mkdir -p "$folder"
    rm -f "$folder/CREDITS.txt"
    while IFS="|" read -r name author license; do
        download "https://commons.wikimedia.org/wiki/Special:FilePath/$name?width=1920" "$folder/$name"
        echo "$name: $author, $license, https://commons.wikimedia.org/wiki/File:$name" >> "$folder/CREDITS.txt"
    done < <(grep -v "^#" photos.txt)
    chown "$user:" "$folder/CREDITS.txt"
    echo "photos: $(find "$folder" -name "*.jp*g" | wc -l)"
}

function music {
    local folder=$home/Music/Demo
    as_user mkdir -p "$folder"
    while read -r name; do
        download "https://incompetech.com/music/royalty-free/mp3-royaltyfree/${name// /%20}" "$folder/$name"
    done < <(grep -v "^#" music.txt)
    echo "All songs: Kevin MacLeod (incompetech.com), CC BY 4.0, https://creativecommons.org/licenses/by/4.0/" \
        > "$folder/CREDITS.txt"
    chown "$user:" "$folder/CREDITS.txt"
    echo "songs: $(find "$folder" -name "*.mp3" | wc -l)"
}

for step in $steps; do
    echo "== $step"
    case $step in
        packages | contacts | calendar | photos | music) $step ;;
        *) echo "Unknown step: $step"; exit 1 ;;
    esac
done

if [ -n "$failed" ]; then
    echo "Failed:$failed"
    exit 1
fi
