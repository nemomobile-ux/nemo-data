# Nemo Mobile demo data

Scripts that prepare a Nemo Mobile phone for a demo or a test: packages, contacts, messages, calls, calendar events,
photos and music. All people, messages and events are invented.

## Usage

From a computer that reaches the phone over SSH as root:

```bash
./run-on-phone.sh PHONE USER [STEP...]
```

- `PHONE`: the address of the phone, for example `192.168.2.15`.
- `USER`: the user who gets the data, usually `nemo`.
- `STEP`: one or more of `packages`, `platform-apps`, `contacts`, `calendar`, `weather`, `photos` and `music`.
  Without a step, all of them run.

The script copies the files to `/var/tmp/demo-phone` on the phone and runs `demo-phone.sh` there. Data that is there
already stays, so the script can run again.

## What each step does

- `packages`: installs every Glacier app of devel:NemoMobile, every app of the Sailfish OS apps repository (added
  when missing), and the packages in `packages.txt`. Development, debug and test packages are left out. A package
  that fails is reported, and the others are still installed.
- `platform-apps`: installs the apps of other platforms in `platform-apps.txt` (Kirigami, GNOME and Phosh apps from
  openSUSE Tumbleweed), to show that they run on Nemo too. They need much space.
- `contacts`: imports the 30 contacts of `addressbook-demo.vcf`, then adds four conversations and three calls with
  `test-data.sh`. It needs `nemo-qml-plugin-contacts-qt6-tools` and `libcommhistory-qt6-tools`. To remove the messages
  and calls again, run `commhistory-tool deleteall -groups` as the user.
- `calendar`: adds events on every weekday of the current week to the Calindori calendar, with places in several
  cities. Close Calindori first.
- `weather`: adds the cities of the calendar events to Weather (Prague, Brno, Vienna, Paris, London, New York,
  Auckland). Close Weather first.
- `photos`: copies the pictures in `photos/` to `~/Pictures/Demo`.
- `music`: downloads the songs in `music.txt` from incompetech.com to `~/Music/Demo`.

The photos come from Wikimedia Commons, 1920 pixels wide; `photos/CREDITS.txt` names the author and license of each
one. The phone downloads the music itself and writes a `CREDITS.txt` next to it.
