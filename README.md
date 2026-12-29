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

#### Two copies on one Mac

Only one copy of the app runs at a time, because two would write over each other's records. If you open a second one from another place, such as the Downloads folder:

- **The same version:** the open one comes to the front, and the second one closes by itself.
- **Another version:** it tells you which version is open and where it is, and you choose. If you switch, the open one stores its data and quits first. While a focus session is running you can't switch, because that would break it off.

Then put the one you want to keep in Applications and the other one in the Trash. Each user account on a Mac has its own app and its own data. 1.0.0 doesn't know about any of this, see below.

#### From version 1.0.0

After 1.0.0 the app has another internal name (its bundle ID), and macOS takes it for a new app. So the first start is different, once:

1. If 1.0.0 is still open, the new version asks it to quit. If it stays open, the new one says so and closes without copying anything.
2. It copies what 1.0.0 recorded and your settings to their new place, and tells you. If that fails, nothing is lost: it says why, and you can try again.
3. macOS asks for the permissions again. Allow System Events, otherwise nothing is recorded. Notifications, folders and data of other apps are asked for when you use them.
4. If you added brainrot to your login items yourself, check in System Settings > General > Login Items that the new one is there.

The old data is only copied, never changed or deleted. It stays in `~/Library/Application Support/com.example.brainrot` and `~/Library/Preferences/com.example.brainrot.plist`, also when you delete all data in the app. Keep it until you are sure that you don't want to go back, then delete both in the Finder. Don't keep both versions of the app: 1.0.0 still opens beside the new version, and each would record into its own data.

If the new version already had records of its own, it copies nothing over them and says so. To use the old data instead, quit the app and delete what the new version recorded. The next start then copies the old data:

```sh
defaults delete ~/Library/Preferences/io.github.codehand.brainrot.plist
rm -rf ~/Library/Application\ Support/io.github.codehand.brainrot
```

##### If the data can't be copied

If the message says that the disk is full, free up some space and try again. If it says that another copy of the app is still copying, wait for that one.

If something can't be read, the message names the file or folder. Quit both versions of the app and put that one item somewhere else, for example on the Desktop. Don't delete it. Then open the new version again: it copies the rest, and only that item is missing. If it is a folder, everything in it is missing.

If macOS doesn't let you move it, give yourself access first, with the path from the message. That alone may be enough, so try the app again before you move anything:

```sh
chmod -R u+rwX "<path from the message>"
```

`com.example.brainrot.plist` holds nearly everything: your settings and most of what was recorded. So look for a good copy before you go on without it. Move the damaged file away first, then ask macOS, which may still have what was in it:

```sh
mv ~/Library/Preferences/com.example.brainrot.plist ~/Desktop/
defaults read ~/Library/Preferences/com.example.brainrot.plist
```

If that lists your data, open the new version. If it says that the domain does not exist, take the file from a backup: `com.example.brainrot.plist` from Time Machine, or `data.plist` from a backup of `make install`. Then open the new version:

```sh
defaults import ~/Library/Preferences/com.example.brainrot.plist <file from the backup>
```

Once the new version has copied the data, it doesn't copy again by itself. If you find a backup only later, see above for how to use the old data instead.

### Build it yourself

You need macOS 12 or later, [Flutter](https://docs.flutter.dev/get-started/install) 3.32 or later, and Xcode with an Apple Development certificate (Xcode > Settings > Accounts > Manage Certificates).

```sh
git clone https://github.com/codehand/cuddly-waffle.git
cd cuddly-waffle
flutter pub get
make build-signed
make install BACKUP=first-install
```

Use the last two commands for updates as well. `BACKUP` is the name of the backup and can be left out. The signature is there so that macOS keeps the app's permissions after an update. A plain `flutter build` has a new signature each time, so macOS may ask for them again. If the downloaded app is in Applications, move it to the Trash first: `make install` does not replace an app with another signature. Only 1.0.0 it does replace, however it was signed, because macOS asks again after that one [in any case](#from-version-100).

`make install` saves the installed app and its data, also those of 1.0.0, to `~/Documents/brainrot-backup-<date>/<name>` before it replaces anything. It does nothing while a focus session is running. After 20 seconds it checks that no record is missing.

### Go back to the version before

This needs a backup from `make install`. Quit the app from the menu bar, then run this with the date and name of your backup:

```sh
cd ~/Documents/brainrot-backup-<date>/<name> &&
  rm -rf /Applications/brainrot.app &&
  ditto -x -k brainrot.app.zip /Applications
```

The installed version has to go first, because unpacking over it would mix the two.

If the data is damaged too, restore it as well. You lose nearly everything that was recorded after the backup.

```sh
defaults import ~/Library/Preferences/io.github.codehand.brainrot.plist \
  io.github.codehand.brainrot/data.plist
ditto io.github.codehand.brainrot/Application\ Support \
  ~/Library/Application\ Support/io.github.codehand.brainrot
```

To go back to 1.0.0, quit the app, move it to the Trash and put 1.0.0 in Applications, from a backup as above or from [its release](https://github.com/codehand/cuddly-waffle/releases/tag/v1.0.0). It still has its own data, up to the day of the update. What was recorded since stays with the new version. Should you update again later, the new version goes on where it was and does not copy the data of 1.0.0 a second time, unless you delete its own first, as described [above](#from-version-100). If you need the data of 1.0.0 from the backup, use the commands above with `com.example.brainrot` in place of `io.github.codehand.brainrot`. In a backup that was made before the update, `data.plist` and `Application Support` lie directly in its folder and belong to `com.example.brainrot`.

<br>

## Work on the code

```sh
flutter run -d macos
flutter analyze
flutter test
```

`flutter run` starts a Debug build. It has an ID and data of its own, so it leaves the installed app alone.

In an older checkout, where `macos/Runner/Configs/AppInfo.xcconfig` has no `.debug`, it still had the ID of the installed app. When it ran for the first time, macOS moved the records and settings of the installed app into its container, and the installed app started empty. To bring them back, quit both and run this once:

```sh
[ ! -e ~/Desktop/brainrot-since.plist ] &&
  defaults export ~/Library/Preferences/io.github.codehand.brainrot.plist \
  ~/Desktop/brainrot-since.plist &&
  defaults import ~/Library/Preferences/io.github.codehand.brainrot.plist \
  ~/Library/Containers/io.github.codehand.brainrot/Data/Library/Preferences/io.github.codehand.brainrot.plist
```

An entry that both have is taken from the old records. That is most of what the installed app recorded in the meantime, which is then only in `brainrot-since.plist` on the Desktop. Entries that only the installed app has stay, such as the key presses of later days. While that file is there, the command does nothing and says nothing, so move it away and run the command again if the import fails, for example because macOS does not let Terminal read the container, and also before you do the same for the other ID. If it is 1.0.0 that lost its records, use `com.example.brainrot` in place of `io.github.codehand.brainrot`. A newer version that is already installed copies them only as described [above](#from-version-100).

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
defaults export ~/Library/Preferences/io.github.codehand.brainrot.plist \
  /tmp/brainrot.plist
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
