<img src="assets/readme/waffle.svg" width="100%" alt="The word WAFFLE made of waffles, with a black cat sitting on the L. A marker moves along one day, and the squares above it turn blue for work, orange for distraction and grey for everything else.">

# Cuddly Waffle

A macOS app that shows where the time at your Mac goes. It notes which app is in front and draws each day as one strip. Blue is work, orange is distraction, grey is everything else.

[Install it](#install-it) &nbsp;&nbsp; [What it shows](#what-it-shows) &nbsp;&nbsp; [Privacy](#what-it-records) &nbsp;&nbsp; [Work on the code](#work-on-the-code)

<img src="test/ui/goldens/en_day_1000.png" width="100%" alt="The Day view: 2 hours 41 minutes of work out of 5 hours 38 minutes at the Mac, the strip of the day, and a list of apps with their times.">

The numbers in these pictures are made up. In the menu bar and in System Settings the app is called `brainrot`. It speaks Vietnamese, English, Japanese and Russian.

<br>

## What it shows

### Day

The sentence at the top is your working time and your time at the Mac. Click a block on the strip to see which apps were in it. If an app is in the wrong group, move it, and the earlier days change too.

There is also a health score from 0 to 100. Time at the Mac is 40% of it and the share of work is 30%. Switching between apps and keeping to your limits are 15% each.

### Week and month

<img src="test/ui/goldens/en_week_1000.png" width="49%" alt="The Week view: seven strips under each other, with work time and score per day."> <img src="test/ui/goldens/en_month_1000.png" width="49%" alt="The Month view: a calendar with working time and a small strip on every day.">

The week finds the two hours in which you work most. In the month, click a day to open it.

### Focus

<img src="test/ui/goldens/en_focus_chooser_1000.png" width="49%" alt="Starting a focus session: its length, and the apps that count as a distraction."> <img src="test/ui/goldens/en_focus_run_1000.png" width="49%" alt="A running session with 15:22 left and two distractions so far.">

Pick a length and the apps that count as a distraction. You can still open them, but it lowers the score of the session. A session can start now, later today or tomorrow.

### Limits and reminders

<img src="test/ui/goldens/en_rules_1000.png" width="100%" alt="Apps and rules: one row per app with its group, limit per day, reminder and time today.">

Every app has one row with its group, its limit per day and when to remind you. The settings are under the table, and so is the button that deletes everything the app has recorded.

### Background and storage

<img src="test/ui/goldens/en_background_1000.png" width="49%" alt="Apps running in the background, with CPU time and memory, under the temperature of the processor today."> <img src="test/ui/goldens/en_storage_1000.png" width="49%" alt="Storage: caches that can be cleared now, and things to check before deleting.">

Background lists the apps that run while you are not using them, and what they cost in CPU time and memory. Above the list it shows how hot the processor is now, the highest it was measured today, and today as a strip. On a Mac whose sensors it doesn't know, it says in words what macOS says. You can't quit anything from there.

Storage measures the caches of developer tools such as Go, Gradle and npm, and can clear them. Docker volumes are counted but never deleted, because they may hold a project's database.

It knows a few more places that fill up on a Mac used for development:

- The cache of Chrome in `~/Library/Caches/Google/Chrome`. It is not cleared while Chrome is running. Bookmarks, history and passwords are stored elsewhere and stay.
- The browsers that Playwright downloaded into `~/Library/Caches/ms-playwright`, and only those: each folder that Playwright itself names for a download, such as `chromium-1260`. Everything else in that folder stays. Playwright MCP and `playwright-cli` keep browser profiles there, with what you are logged in to, and no download brings those back.
- The browsers that Puppeteer (`~/.cache/puppeteer`) and Camoufox (`~/Library/Caches/camoufox`) downloaded. Like those of Playwright, they have to be downloaded again before the next run, and the row names the command.
- The browser of Camoucat, as Camoufox is now called, in `~/Library/Caches/camoucat/browsers`. It has a row of its own, and only that folder is cleared: beside it, Camoucat Pro keeps saved browser sessions in `pro/profiles`, and no download brings those back. The old folder keeps its row, because a browser installed before the rename stays there and is still used. That row is not cleared while such sessions may be in it, and says so.
- Old versions of Claude Code in `~/.local/share/claude/versions`, about 300 MB each. The version that `~/.local/bin/claude` points to stays, and so does every version that is still running in some terminal. If the app can't tell which version is the current one, it clears nothing.
- Large folders in `/private/tmp`, 50 MB or more. These are only listed, each with a button that shows it in Finder. There is no button to clear them, because the app can't know whether a script still needs one.
- The `Library` folder of each Unity project, often several gigabytes. Unity makes it again the next time you open the project, and that opening is slow.

Unity projects can be anywhere, so you say where to look. At the end of the tab, one line offers to choose a folder with the macOS folder chooser. The app then looks for projects in that folder and up to four folders below it. It never searches your whole home folder, follows no link, and skips hidden folders.

<img src="test/ui/goldens/en_storage_unity_1000.png" width="100%" alt="Storage with a Unity project among the caches: its row is open and shows the Library folder and what clearing costs.">

- It refuses your home folder itself, anything outside it or on another disk, and `~/Library` and the Trash, and says why. Desktop, Documents and Downloads are allowed, because that is where projects often are. macOS may ask once whether the app may read them; if you say no, the folder is marked and nothing in it is searched.
- A project is a folder with `Assets`, `Packages`, `ProjectSettings/ProjectVersion.txt` and a `Library` folder. Each one gets its own row, also each git worktree of the same project, and is cleared on its own after a question that names the project and its folder.
- Only what is inside `Library` is deleted. `Assets`, `Packages`, `ProjectSettings`, `UserSettings`, `Build` and everything else stay.
- Nothing is cleared while Unity has the project open, with a window or in batch mode, or while any other program uses the project folder. A `Temp/UnityLockfile` that a crash left behind stops blocking after ten minutes if no program holds it.
- The folders you chose are stored, and the button that deletes everything the app has recorded removes them too. Names and sizes of projects are never stored.

Apple Intelligence gets a note of its own, apart from everything that can be cleared. Its models take several gigabytes in `/System/Library/AssetsV2`, about 10 GB on one Mac, and only macOS can remove them. If you don't use Apple Intelligence, the note says where to turn it off and opens that page of System Settings. macOS then removes the models when it needs the space.

macOS doesn't let an app look into these folders unless it has Full Disk Access, and the app doesn't ask for that. So the note usually has no size and says so. With that access it shows the size, from 1 GB on, which may stay the same for a while after you turn Apple Intelligence off. The app never deletes these files and never counts them as clearable. On macOS 27, which no longer has that switch, the note is left out.

The folders stay whether Apple Intelligence is on or off, so without that access the app can't see that you turned it off. The note therefore has a button that hides it. One line then stands in its place and brings the note back, and so does the button that deletes everything the app has recorded.

A folder that the app can't read is never shown as empty: its row says that macOS denied access, and has no size and no button.

It also knows one place of macOS itself. Photo analysis (`mediaanalysisd`) leaves unfinished copies of its models in `~/Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache`, which can add up to tens of gigabytes. Storage counts and clears only these copies, named `<hash>.tmp.<number>.bundle`. The finished models stay, and so does a copy that is in use or was written in the last ten minutes. The folder belongs to another program, so macOS may ask whether the app may read it. If macOS says no, the row says so and shows no size.

### Menu bar

<img src="macos/native_preview/rendered/panel_en.png" width="348" alt="The menu bar panel: work time today, the strip, a button that starts 25 minutes of focus, and a button with a moon that turns the screen off.">

The menu bar has today's working time, or the time left in a session. Click it for this panel.

The button with the moon turns the screen off, and only the screen: the Mac keeps running, and so does a session. It waits 5 seconds first, so that you can let go of the mouse. The menu bar counts them down, and a click there cancels. The time with the screen off is not counted for any app. On battery or with the lid closed, macOS may still put the Mac to sleep, and the screen may lock if your settings say so. The same holds on power for a Mac that is set to sleep after a time: while the screen is on, macOS keeps the Mac from sleeping on its own, and once the screen is off it no longer does. Whether your Mac does that is set in System Settings, under Energy or Battery.

<br>

## What it records

The app has no account and makes no network connection. If you use Docker, it talks to Docker through the local socket on the same Mac.

It records which app is in front and for how long. It also counts key presses and mouse clicks per app. The system counters it reads have no information about which key was pressed.

After 30 days the list of apps is dropped and only the working time, the total and the score of that day are kept.

After five minutes without a key or the mouse you count as away. You can change the five minutes in Apps and rules. Films and calls still count as time at the Mac.

<br>

## Install it

You need a Mac with Apple silicon (M1 or later) and macOS 12 or later. On a Mac with an Intel processor the download does not run.

1. Download the `.tar.gz` file and `checksum.txt` from the [latest release](https://github.com/codehand/cuddly-waffle/releases/latest).
2. Check that the download is complete. In Terminal:

   ```sh
   cd ~/Downloads
   shasum -a 256 -c checksum.txt
   ```

   It has to say `OK` after the name of the file. If it finds no such file, the browser may have unpacked or renamed it.
3. Double-click the `.tar.gz` file to unpack it, and move `brainrot.app` to Applications.
4. Open the app. macOS blocks it, because it is not signed with a certificate from Apple and not checked by Apple. In the message choose Done (Cancel on older versions), not Move to Trash.
5. Open System Settings > Privacy & Security, scroll down to Security and choose Open Anyway next to brainrot. On macOS 12 it is in System Preferences > Security & Privacy > General. This is needed once per download.

macOS then asks whether brainrot may control System Events. Allow it, otherwise the app can't see which app is in front and records nothing. If you said no, the Day view tells you which switches to turn on. macOS before 27 calls the first of them Accessibility.

Other questions come only when you use what needs them: notifications when you turn on reminders in Apps and rules, and access to data of other apps or to a folder when Storage measures it.

The app starts in the language of your Mac if that is Vietnamese, English, Japanese or Russian, otherwise in English. You can change it under the table in Apps and rules.

Closing the window only hides it. To quit, use the menu bar or Cmd+Q.

### Update

The app doesn't look for updates, because it makes no network connection. Quit it from the menu bar, then do the five steps again and replace the app in Applications. The new download needs Open Anyway as well. What it has recorded and your settings stay, because they are not stored inside the app.

### Build it yourself

You need macOS 12 or later, [Flutter](https://docs.flutter.dev/get-started/install) 3.32 or later, and Xcode with an Apple Development certificate (Xcode > Settings > Accounts > Manage Certificates).

```sh
git clone https://github.com/codehand/cuddly-waffle.git
cd cuddly-waffle
flutter pub get
make build-signed
make install BACKUP=first-install
```

Use the last two commands for updates as well. `BACKUP` is the name of the backup and can be left out. The signature is there so that macOS keeps the app's permissions after an update; a plain `flutter build` loses them every time. If the downloaded app is in Applications, move it to the Trash first: `make install` does not replace an app with another signature.

`make install` saves the installed app and its data to `~/Documents/brainrot-backup-<date>/<name>` before it replaces anything. It does nothing while a focus session is running. After 20 seconds it checks that no record is missing.

### Go back to the version before

This needs a backup from `make install`. Quit the app from the menu bar, then run this with the date and name of your backup:

```sh
cd ~/Documents/brainrot-backup-<date>/<name> &&
  rm -rf /Applications/brainrot.app &&
  ditto -x -k brainrot.app.zip /Applications
```

The installed version has to go first, because unpacking over it would mix the two.

If the data is damaged too, restore it as well. You lose what was recorded after the backup.

```sh
defaults import com.example.brainrot data.plist
ditto "Application Support" ~/Library/Application\ Support/com.example.brainrot
```

<br>

## Work on the code

```sh
flutter run -d macos
flutter analyze
flutter test
```

There are more than 1,800 tests. Some compare pictures of the interface, and those only run on macOS because text looks different on other systems. After a change you wanted, update the pictures with `flutter test --update-goldens test/ui/<file>.dart`.

| Folder | What is in it |
| --- | --- |
| [`lib/ui`](lib/ui/README.md) | The interface, and how to add a view or a language |
| `lib/services` | Recording, storage, scores, sessions, reminders |
| `lib/models` | What is stored, and how older versions wrote it |
| `macos/Runner` | The window and the menu bar panel, in Swift |
| [`docs/decisions`](docs/decisions) | Why some things work the way they do |

To see the interface with your own data, export the data and let a test draw it. The app does not start and your data is only read.

```sh
defaults export com.example.brainrot /tmp/brainrot.plist
BRAINROT_EXPORT=/tmp/brainrot.plist BRAINROT_IMAGES=/tmp/brainrot-images \
  flutter test test/tools/export_preview_test.dart
```

`make package` builds the app and packs it into `release/`, with a checksum.

To copy the app to a Mac without the source, pack it with `ditto`. `zip -r` breaks the signature.

```sh
ditto -c -k --keepParent build/macos/Build/Products/Release/brainrot.app brainrot.app.zip
```

Found a bug? [Open an issue](https://github.com/codehand/cuddly-waffle/issues) and say which macOS version you are on. Pull requests are welcome. The code is under the [MIT License](LICENSE).

<br>

Built by [Mofy](https://codehand.github.io/) in Ho Chi Minh City. Have a process to fix or a product to start? Write to [tamthanh770@gmail.com](mailto:tamthanh770@gmail.com).
