#!/bin/bash
# Prepares a phone for a demo: packages, contacts, favorites, messages, calls, calendar, alarms, notifications, browser
# tabs, weather places, photos, music, documents and a video.
# Runs ON the phone as root.
# What is there already stays, so the script can run again. Start it from the computer with run-on-phone.sh.
# Usage: demo-phone.sh USER [STEP...]
# Steps: packages platform-apps contacts favorites messages calendar alarms notifications browser-tabs weather photos
#        music documents videos (default: all)
cd "$(dirname "$(realpath "$0")")" || exit 1 #"
user=$1
shift
steps=${*:-packages platform-apps contacts favorites messages calendar alarms notifications browser-tabs weather \
    photos music documents videos}
uid=$(id -u "$user") || exit 1
home=$(getent passwd "$user" | cut -d: -f6)
apps_repo=https://download.opensuse.org/repositories/devel:/NemoMobile:/sailfishos-apps/openSUSE_Tumbleweed/
# The account of the phone messages and calls without a modem, as in commhistory-demo.json
ring_account=/org/freedesktop/Telepathy/Account/ring/tel/account0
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

# install PACKAGE...: each one alone, so that one that fails (not found, disk full) does not stop the others
function install {
    local package
    for package in "$@"; do
        if ! rpm -q "$package" > /dev/null; then
            zypper --non-interactive install --no-recommends "$package" || failed="$failed $package"
        fi
    done
}

# repo_alias URL_PART: the alias of the repository whose URL contains URL_PART, whatever it is called
function repo_alias {
    zypper lr -u | grep -F "$1" | cut -d"|" -f2 | tr -d " "
}

# repo_apps ALIAS [NAME]: the packages of a repository, without development, debug and test packages; NAME is a search
# pattern such as "glacier-*"
function repo_apps {
    zypper --non-interactive --no-refresh search --repo "$1" --type package $2 \
        | awk -F"|" 'NF >= 4 && $2 !~ /^ *Name *$/ {gsub(/ /, "", $2); print $2}' \
        | grep -v -E -- "-(devel|debuginfo|debugsource|tests?)$"
}

# Every Glacier app of devel:NemoMobile, every app of the Sailfish OS apps repository (added when missing), and
# packages.txt
function packages {
    local alias
    alias=$(repo_alias "/NemoMobile/openSUSE")
    if [ -n "$alias" ]; then
        install $(repo_apps "$alias" "glacier-*")
    fi
    alias=$(repo_alias "NemoMobile:/sailfishos-apps/")
    if [ -z "$alias" ] \
            && curl --fail --silent --head --location --output /dev/null "${apps_repo}repodata/repomd.xml"; then
        alias=sailfishos-apps
        zypper --non-interactive addrepo --refresh "$apps_repo" "$alias"
    fi
    if [ -n "$alias" ]; then
        zypper --non-interactive --gpg-auto-import-keys refresh "$alias"
        install $(repo_apps "$alias")
    fi
    install $(grep -v "^#" packages.txt)
}

# Apps of other platforms (Kirigami, GNOME, Phosh), to show that they run too
function platform-apps {
    install $(grep -v "^#" platform-apps.txt)
}

function contacts {
    local check
    install nemo-qml-plugin-contacts-qt6-tools
    check=$(as_user mktemp /tmp/demo-contacts.XXXXXX)
    as_user vcardconverter --export "$check" > /dev/null 2>&1
    if grep -q "^FN:Aisha Rahman" "$check"; then
        echo "The demo contacts are there already"
    else
        bash ./test-data.sh "$user" "$PWD/addressbook-demo.vcf" || failed="$failed contacts"
    fi
    rm -f "$check"
}

function favorites {
    install qt6-declarative-tools
    as_user env QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 demo-favorites.qml 2>&1 | grep "favorites" \
        || failed="$failed favorites"
}

# Conversations and calls with the demo contacts. The dates in the file move so that 2026-01-10 becomes today, or
# yesterday before 8:00, so that no event lies in the future.
function messages {
    local day=20260110
    install libcommhistory-qt6-tools
    if [ -n "$(as_user commhistory-tool listgroups 2> /dev/null)$(as_user commhistory-tool listcalls 2> /dev/null)" ]
    then
        echo "There are messages or calls already"
        return
    fi
    if [ "$(date +%H%M)" -lt 0800 ]; then
        day=20260111
    fi
    as_user commhistory-tool import-json -relativeDate $day "$PWD/commhistory-demo.json" 2> /dev/null \
        || failed="$failed messages"
    echo "conversations: $(as_user commhistory-tool listgroups 2> /dev/null | grep -c "^Group")"
    echo "calls: $(as_user commhistory-tool listcalls 2> /dev/null | grep -c "^[0-9]")"
}

# event DAY START END TITLE LOCATION LATITUDE LONGITUDE [ALARM]: DAY is "today" or days from the Monday of this week, so
# that the week view shows events on every weekday; ALARM is the UTC time of a reminder, e.g. 20260110T080000Z
function event {
    local day=today
    local alarm=()
    if [ -n "$8" ]; then
        alarm=("BEGIN:VALARM" "ACTION:DISPLAY" "DESCRIPTION:$4" "TRIGGER;VALUE=DATE-TIME:$8" "END:VALARM")
    fi
    if [ "$1" != today ]; then
        day="$(date -d "-$(($(date +%u) - 1)) days" +%F) +$1 days"
    fi
    day=$(date -d "$day" +%Y%m%d)
    printf '%s\r\n' "BEGIN:VEVENT" "UID:nemo-demo-$day-$2" "DTSTAMP:$(date -u +%Y%m%dT%H%M%SZ)" "SUMMARY:$4" \
        "DTSTART:${day}T${2}00" "DTEND:${day}T${3}00" "LOCATION:$5" "GEO:$6;$7" "${alarm[@]}" "END:VEVENT"
}

# The events of this week in calendar-demo.ics. Calindori gets them when its calendar is empty, Glacier's calendar
# (mkcal) every time: an event with the same UID replaces the old one, so a second run in the same week adds nothing.
function calendar {
    local config=$home/.config/calindorirc
    local ics=$PWD/calendar-demo.ics
    local file
    install qt6-declarative-tools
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
    } > "$ics"
    echo "events: $(grep -c "^BEGIN:VEVENT" "$ics")"

    as_user env QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 import-ics.qml -- "$ics" \
        || failed="$failed calendar-mkcal"

    file=$(sed -n '/^\[personal\]/,/^\[/s/^file=//p' "$config" 2> /dev/null)
    if grep -q "^BEGIN:VEVENT" "$file" 2> /dev/null; then
        echo "Calindori has events already"
        return
    fi
    if pgrep -u "$user" -x calindori > /dev/null; then
        echo "Close Calindori first: it would overwrite the new events"
        failed="$failed calendar-calindori"
        return
    fi
    if [ -z "$file" ]; then
        file=$home/.local/share/calindori/calindori_personal.ics
        as_user mkdir -p "$(dirname "$file")" "$home/.config"
        printf '[general]\nactiveCalendar=personal\ncalendars=personal\n\n[personal]\nfile=%s\n' "$file" > "$config"
        chown "$user:" "$config"
    fi
    cp "$ics" "$file"
    chown "$user:" "$file"
    echo "Calindori: $file"
}

function alarms {
    install qt6-declarative-tools
    as_user env QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 demo-alarms.qml -- add 2>&1 | grep "alarm" \
        | grep -v alarmTriggers
}

# qstring TEXT: TEXT as a QVariant in a QDataStream, in base64: an argument of a remote action of lipstick
function qstring {
    local length
    length=$(printf %s "$1" | iconv -t UTF-16BE | wc -c)
    {
        printf '\x00\x00\x00\x0a\x00'
        printf "$(printf '\\x%02x' $((length >> 24)) $((length >> 16 & 255)) $((length >> 8 & 255)) $((length & 255)))"
        printf %s "$1" | iconv -t UTF-16BE
    } | base64 -w0
}

# sms_notification REPLACES_ID NAME NUMBER PHOTO TEXT: the notification of a new SMS as messagesd of glacier-messages
# posts it: the name and the photo of the contact, and a tap opens the conversation. Prints its id.
function sms_notification {
    local action
    # AAAAAQAB is true: show the window
    action="org.nemomobile.qmlmessages / org.nemomobile.qmlmessages startConversation $(qstring "$ring_account")"
    action="$action $(qstring "$3") AAAAAQAB"
    as_user gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
        --method org.freedesktop.Notifications.Notify "'Messages'" "$1" \
        "'/usr/share/glacier-messages/glacier-messages.png'" "'$2'" "'$5'" "['default', '']" \
        "{'image-path': <'$4'>, 'urgency': <byte 1>, 'x-nemo-display-on': <true>, 'x-nemo-priority': <120>, \
'x-nemo-remote-action-default': <'$action'>, 'x-nemo-timestamp': <'$(date -u +%FT%TZ)'>}" -- -1 \
        | tr -dc "0-9 " | awk '{print $NF}'
}

# A new SMS from Aisha Rahman, a missed call from Oliver Smith and the reminder of today's customer presentation, as
# the apps post them: the name and the photo of the contact, and the tap actions of the apps (the conversation, the
# call log, the calendar). commhistoryd and glacier-alarm-listener post their own notifications for the missed call
# and the reminder. messagesd posts one only for an SMS from the modem, so the step posts it; its id goes to a file for
# the next run.
function notifications {
    local file=$home/.cache/nemo-demo/notifications.ids
    local text="See you at the stand-up on the Old Town Square"
    local old=0 found=0 name number photo group trigger
    install qt6-declarative-tools libcommhistory-qt6-tools
    if [ -f "$file" ]; then
        read -r old _ < "$file"
    fi
    as_user mkdir -p "$(dirname "$file")"
    while IFS="|" read -r name number photo; do
        found=$((found + 1))
        if [ "$name" = "Oliver Smith" ]; then
            as_user commhistory-tool addcall "$ring_account" "$number" missed 2> /dev/null || failed="$failed call"
            continue
        fi
        group=$(as_user commhistory-tool listgroups 2> /dev/null \
            | sed -n "s/^Group \([0-9]*\) .*account0:$number\].*/\1/p" | head -1)
        if [ -z "$group" ]; then
            as_user commhistory-tool add -newgroup -sms -in -text "$text" "$ring_account" "$number" > /dev/null 2>&1
        elif ! as_user commhistory-tool list -group "$group" 2> /dev/null | grep -qF "$text"; then
            as_user commhistory-tool add -group "$group" -sms -in -text "$text" "$ring_account" "$number" 2> /dev/null
        fi
        sms_notification "$old" "$name" "$number" "$photo" "$text" > "$file"
        chown "$user:" "$file"
    done < <(as_user env QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 QT_MESSAGE_PATTERN=%{message} \
        qml6 demo-contacts.qml -- "Aisha Rahman" "Oliver Smith" 2>&1 | grep "|")
    if [ $found != 2 ]; then
        echo "Run the contacts step first"
        failed="$failed notifications"
    fi

    # mkcal drops an alarm less than about a minute ahead
    trigger=$(date -u -d "+2 min" +%Y%m%dT%H%M00Z)
    {
        printf '%s\r\n' "BEGIN:VCALENDAR" "PRODID:-//Nemo Mobile//demo-phone//EN" "VERSION:2.0"
        event today 1800 1930 "Customer presentation" "Letná Park\\, Prague" 50.0958 14.4200 "$trigger"
        printf '%s\r\n' "END:VCALENDAR"
    } > reminder-demo.ics
    as_user env QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 import-ics.qml -- "$PWD/reminder-demo.ics" \
        || failed="$failed reminder"
    echo "The reminder comes at $(date -d "+2 min" +%H:%M)"
}

# Open tabs of the browser: nemomobile.net and three well-known sites. Added when nemomobile.net is not open yet.
function browser-tabs {
    local config=$home/.config/NemoMobile/glacier-browser.conf
    local size
    if sed -n '/^\[tabs\]/,/^\[/p' "$config" 2> /dev/null | grep -q "url=https://nemomobile.net/$"; then
        echo "The browser has the demo tabs already"
        return
    fi
    if pgrep -u "$user" -x glacier-browser > /dev/null; then
        echo "Close the browser first: it would overwrite the tabs"
        failed="$failed browser-tabs"
        return
    fi
    as_user mkdir -p "$(dirname "$config")"
    as_user touch "$config"
    if ! grep -q "^\[tabs\]" "$config"; then
        printf '\n[tabs]\nsize=0\n' >> "$config"
    fi
    size=$(sed -n '/^\[tabs\]/,/^\[/s/^size=//p' "$config")
    TABS=$(i=${size:-0}
        for url in https://nemomobile.net/ https://en.wikipedia.org/wiki/Nemo_Mobile https://www.openstreetmap.org/ \
                https://kde.org/; do
            i=$((i + 1))
            printf '%s\\url=%s\n%s\\title=\n%s\\icon=\n%s\\thumbPath=\n' $i "$url" $i $i $i
        done
        echo "size=$i") \
        awk '/^\[/ {tabs = ($0 == "[tabs]")} tabs && /^size=/ {print ENVIRON["TABS"]; next} {print}' "$config" \
        > "$config.new"
    mv "$config.new" "$config"
    chown "$user:" "$config"
    echo "tabs: $(sed -n '/^\[tabs\]/,/^\[/s/^size=//p' "$config")"
}

# The cities of the calendar events. QSettings stores the JSON list with escaped quotes: cities=[\"Brno\"]. Other
# settings and the selected city stay; Prague is selected only when no city is.
function weather {
    local config=$home/.config/NemoMobile/glacier-weather.conf
    if grep -q "^cities=.*Prague" "$config" 2> /dev/null; then
        echo "Weather has the demo cities already"
        return
    fi
    if pgrep -u "$user" -x glacier-weather > /dev/null; then
        echo "Close Weather first: it would overwrite the cities"
        failed="$failed weather"
        return
    fi
    as_user mkdir -p "$(dirname "$config")"
    if ! grep -q "^\[General\]" "$config" 2> /dev/null; then
        printf '[General]\n' >> "$config"
    fi
    # ENVIRON, not awk -v: -v would turn the \" into "
    CITIES='cities=[\"Prague\",\"Brno\",\"Vienna\",\"Paris\",\"London\",\"New York\",\"Auckland\"]' \
        awk '/^cities=/ {next} {print} /^\[General\]$/ {print ENVIRON["CITIES"]}' "$config" > "$config.new"
    if ! grep -q "^selectedCity=." "$config.new"; then
        sed -i '/^selectedCity=/d; /^\[General\]$/a selectedCity=Prague' "$config.new"
    fi
    mv "$config.new" "$config"
    chown "$user:" "$config"
    grep -E "^(cities|selectedCity)=" "$config"
}

function photos {
    local folder=$home/Pictures/Demo
    as_user mkdir -p "$folder"
    cp photos/* "$folder/"
    chown "$user:" "$folder"/*
    echo "photos: $(find "$folder" -name "*.jp*g" | wc -l)"
}

function documents {
    local folder=$home/Documents/Demo
    as_user mkdir -p "$folder"
    cp documents/* "$folder/"
    chown "$user:" "$folder"/*
    echo "documents: $(find "$folder" -type f | wc -l)"
}

function videos {
    local folder=$home/Videos/Demo
    as_user mkdir -p "$folder"
    cp videos/* "$folder/"
    chown "$user:" "$folder"/*
    echo "videos: $(find "$folder" -name "*.webm" | wc -l)"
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
        packages | platform-apps | contacts | favorites | messages | calendar | alarms | notifications | browser-tabs \
            | weather | photos | music | documents | videos)
            $step ;;
        *) echo "Unknown step: $step"; exit 1 ;;
    esac
done

if [ -n "$failed" ]; then
    echo "Failed:$failed"
    exit 1
fi
