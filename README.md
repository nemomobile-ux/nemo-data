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
- `STEP`: one or more of `packages`, `contacts`, `calendar`, `photos` and `music`. Without a step, all of them run.

The script copies the files to `/var/tmp/demo-phone` on the phone and runs `demo-phone.sh` there. Data that is there
already stays, so the script can run again.

## What each step does

- `packages`: installs the packages in `packages.txt` and adds the repository of the Sailfish OS apps. A package that
  no repository has is reported and skipped.
- `contacts`: imports the 30 contacts of `addressbook-demo.vcf`, then adds four conversations and three calls with
  `test-data.sh`. It needs `nemo-qml-plugin-contacts-qt6-tools` and `libcommhistory-qt6-tools`. To remove the messages
  and calls again, run `commhistory-tool deleteall -groups` as the user.
- `calendar`: adds events on every weekday of the current week to the Calindori calendar, with places in several
  cities. Close Calindori first.
- `photos`: downloads the pictures in `photos.txt` from Wikimedia Commons to `~/Pictures/Demo`.
- `music`: downloads the songs in `music.txt` from incompetech.com to `~/Music/Demo`.

The phone downloads the photos and music itself, so this repository holds no third-party media. Each folder gets a
`CREDITS.txt` with the author and license of every file.
