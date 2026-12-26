# Nemo Mobile demo data

Scripts that prepare a Nemo Mobile phone for a demo or a test: packages, contacts, messages, calls, calendar events,
photos, music, documents and a video. All people, messages and events are invented.

## Usage

From a computer that reaches the phone over SSH as root:

```bash
./run-on-phone.sh PHONE USER [STEP...]
```

- `PHONE`: the address of the phone, for example `192.168.2.15`.
- `USER`: the user who gets the data, usually `nemo`.
- `STEP`: one or more of `packages`, `platform-apps`, `contacts`, `favorites`, `messages`, `calendar`, `alarms`,
  `notifications`, `browser-tabs`, `weather`, `photos`, `music`, `documents` and `videos`. Without a step, all of them
  run.

The script copies the files to `/var/tmp/demo-phone` on the phone and runs `demo-phone.sh` there. Data that is there
already stays, so the script can run again.

## What each step does

- `packages`: installs every Glacier app of devel:NemoMobile, every app of the Sailfish OS apps repository (added
  when missing), and the packages in `packages.txt`. Development, debug and test packages are left out. A package
  that fails is reported, and the others are still installed.
- `platform-apps`: installs the apps of other platforms in `platform-apps.txt` (Kirigami, GNOME and Phosh apps from
  openSUSE Tumbleweed), to show that they run on Nemo too. They need much space.
- `contacts`: imports the 30 contacts of `addressbook-demo.vcf` with `test-data.sh`. It installs
  `nemo-qml-plugin-contacts-qt6-tools` when missing.
  The phone numbers come from ranges reserved for films and examples (UK, US, Canada, Australia, Ireland, France,
  Sweden); `check-numbers.py` checks them, the numbers in `commhistory-demo.json`, and that mail and web addresses use the
  reserved `.example` domain.
- `favorites`: marks Aisha Rahman, Mateo González, Oliver Smith and Yuki Tanaka as favorites with
  `demo-favorites.qml`; the contact list shows them at the top. Run it after `contacts`.
- `messages`: imports the conversations and calls of `commhistory-demo.json` with the demo contacts
  (`commhistory-tool import-json`). The dates move so that 2026-01-10 becomes today, or yesterday before 8:00: keep
  the events of that day before 8:00. It installs `libcommhistory-qt6-tools` when missing. Nothing is imported when
  the user has messages or calls already. To remove them again, run `commhistory-tool deleteall -groups -calls` as the
  user.
- `calendar`: adds events on every weekday of the current week, with places in several cities, to the calendar of
  Glacier (mkcal, the default notebook) and to the Calindori calendar. `import-ics.qml` imports them into mkcal with
  `qml6` from `qt6-declarative-tools`, which the step installs when missing. An event with the same UID replaces the
  old one, so a second run in the same week adds nothing; a run in another week adds the events of that week.
  Calindori gets the events only when its calendar is empty. Close Calindori first.
- `alarms`: replaces the alarms of the clock with four demo alarms (`demo-alarms.qml`): 6:30 on workdays, 7:45 every
  day, 14:15 once and a disabled one at 9:30 on weekends. Earlier alarms are deleted. They ring: remove them
  with `qml6 demo-alarms.qml -- remove` as the user (`QT_QPA_PLATFORM=offscreen`).
- `notifications`: a new SMS from Aisha Rahman, a missed call from Oliver Smith and the reminder of today's customer
  presentation, as the apps post them: the name and the photo of the contact, and the tap actions of the apps (the
  conversation, the call log, the calendar). The missed call goes into the call history, and commhistoryd posts its
  notification. The reminder is an alarm two minutes ahead on the event of the `calendar` step, and
  glacier-alarm-listener shows it. messagesd of glacier-messages posts a notification only for an SMS from the modem,
  so the step adds the message to the conversation and posts the notification as messagesd does; its id is kept in
  `~/.cache/nemo-demo/notifications.ids`, and a second run replaces it. Each run adds one more missed call. Run it after
  `contacts`: `demo-contacts.qml` finds the numbers and the photos of the two contacts.
- `browser-tabs`: opens nemomobile.net, the Wikipedia article about Nemo Mobile, OpenStreetMap and kde.org as tabs of
  the browser, after the tabs that are open. Nothing is added when nemomobile.net is open already. Close the browser
  first.
- `weather`: adds the cities of the calendar events to Weather (Prague, Brno, Vienna, Paris, London, New York,
  Auckland). Close Weather first.
- `photos`: copies the pictures in `photos/` to `~/Pictures/Demo`.
- `music`: downloads the songs in `music.txt` from incompetech.com to `~/Music/Demo`.
- `documents`: copies the files in `documents/` (text, Markdown, HTML, PDF) to `~/Documents/Demo`.
- `videos`: copies the video in `videos/` to `~/Videos/Demo`.

The photos come from Wikimedia Commons, 1920 pixels wide; `photos/CREDITS.txt` names the author and license of each
one. The phone downloads the music itself and writes a `CREDITS.txt` next to it. The documents and the video were made
for this repository and are CC0 1.0: `make-pdf.py` writes the PDF, and the video is an ffmpeg test pattern:

```bash
ffmpeg -f lavfi -i testsrc2=size=640x360:rate=25:duration=10 -f lavfi -i sine=frequency=440:duration=10 \
    -c:v libvpx-vp9 -b:v 300k -c:a libopus -b:a 48k videos/test-pattern.webm
```
