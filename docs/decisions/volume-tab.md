# The Volume tab: what takes up the disk, and clearing it

## Context

On a Mac used for development, caches of developer tools can take up
much of the disk: build caches, module and package stores, leftover
updates, virtual machines. A second tab on the "Chạy ngầm" page shows
these amounts and lets the user clear what is safe to clear. Deleting is
the one thing this app must never get wrong: a wrong path, a followed
link or a race can lose real work. The app is not sandboxed and runs as
the user.

## Decision

A fixed catalog of known places (lib/ui/volume_model.dart), in two
groups, measured with lstat and cleared only through many checks.

- **Fixed ids, fixed paths.** Every entry is a fixed relative path under
  the home folder, hard-coded in the catalog. No path ever comes from
  the interface, a stored file or the output of a tool. Clearing is
  asked for by entry id. (Images of Docker have no path here; they go by
  the names that Docker itself gives them, see below.) There is one
  exception, with limits of its own: the folders in which Unity projects
  are looked for are chosen by the owner and stored, see "The `Library`
  folders of Unity projects". Four runtime expansions exist, all bounded and
  re-verified like fixed paths: the children of `~/Library/Caches`
  ending in `.ShipIt` (one leftover folder per Electron app), the
  subfolders of `~/.npm/_npx`, which are independent of each other, the
  unfinished copies in the cache of photo analysis, and the old versions
  of Claude Code, see below. A
  test walks the whole catalog and fails on any path that is home
  itself, directly under home, outside the known cache places, or
  anywhere near the folders macOS protects — also so that measuring can
  never trigger a permission prompt. The cache of photo analysis is the
  one exception to that, and the folder of the versions of Claude Code is
  the one place under `~/.local`, which is no cache place; the test names
  both in full.
- **Two places outside the home folder**, as fixed absolute paths:
  `/private/tmp` and the two folders in which macOS keeps the models of
  Apple Intelligence. They are only measured and shown. An entry with
  such a place is never clearable, whatever its group says: `startClear`
  refuses it, the sum of what can be cleared leaves it out, and a test
  names every such path in full. The service takes the folder that stands
  for `/` as a constructor parameter like the home folder, so tests have
  their own `/private/tmp`; without one, and so under `FLUTTER_TEST`, no
  place outside the home folder is looked at.
- **Two groups.** "Dọn được ngay" is made again by the tool when needed;
  every row has its "Dọn" button. "Cần bạn xem trước" holds data,
  settings or things reinstalled only by hand (virtual machines,
  emulators, simulators, tool runtimes and indexes); it gets "Mở trong
  Finder" and one line on how to clear it in its own app. The browsers of
  Playwright, Puppeteer, Camoufox and Camoucat are in the first group
  although a command has to be run before the next test; their texts name
  it. Below both stands what only macOS can remove, see "Apple
  Intelligence".
- **Docker** is read from its socket with a time limit, and only while a
  daemon process runs, because the docker command itself would start
  OrbStack. Every request the app can make stands in docker_socket.dart.
  The number of the row is what the tab can clear: images that no
  container uses, by their own size, and the build cache that the
  default prune takes. It used to contain the volumes, which made it
  much more than could be cleared, without a word about why. Volumes are
  never deleted here, only counted, in a sentence that says why: no
  container right now does not mean no value, they are often the
  databases of projects. Nothing says a part that is zero, and with only
  volumes the row has no number.
- **The button of the Docker row** is `POST /images/prune` and `POST
  /build/prune` with the API's own defaults, so images without a name
  and unused build cache, never `all=true`. It shows only while Docker
  answers and there is something for it to do. It says how much it frees
  itself, "Dọn ≈1,7 GB", because the row beside it says ≈8,2 GB: the two
  are easily taken for one thing, and then too little seems to have
  gone. It was called "Dọn image thừa" before, which left out the build
  cache.
- **Single images** can be deleted one by one. The opened row lists the
  images with a name but without a container, running or stopped, by
  *own* size (`Size - SharedSize`): one of 2 GB may share all but a few
  MB with an image in use. Those with less than 10 MB of their own are
  only counted. Docker's count of containers misses those from before it
  kept images in containerd and those that only mount an image, so the
  containers are checked as well. The dialog asks every time, with every
  name in full, and says what an image that was built here and never
  pushed costs. The list does not guess which ones those are: with the
  containerd store local images have `RepoDigests` too. There is no
  button for all of them.
- **How an image is deleted**: `DELETE /images/{name}`, once per name, over
  the socket that gave the numbers, never with `force`. Docker 29 takes a
  name that is not the last one away without looking at any container, and
  a name may have moved to a newer image since the user said yes. So
  before every request the names of the image (found by its id) must be
  those the dialog showed, and no container may need it. The first
  surprise ends it, and the dialog says which names are gone already. A
  digest goes along with the last tag of its repository, so names that
  are missing after the first request are fine; new ones never are.
  Docker's own refusal, 409, is said with the name of the container.
  `noprune` is not set: images made by the old builder have nameless
  parents, whose layers count as their own size and would stay otherwise.
  What became free is the difference in `LayersSize`, which counts
  everything shared once; a sum of own sizes would not notice that a layer
  of two images is now the own layer of one. Names of images are kept in
  memory only, never stored or logged.
- **"Dừng Gradle rồi dọn".** Gradle leaves a daemon behind after a build,
  and a second one that compiles Kotlin. Both hold `~/.gradle/caches` for
  hours, have no window, and `./gradlew --stop` reaches only the first. So
  the dialog of this one entry offers to stop them. The tab "Chạy ngầm"
  only shows what runs, and that stays so: here the user asks for it, it
  is limited to these two helpers, and both start again by themselves with
  the next build. Nothing else is ever stopped, and there is no general
  "stop the program".
  - *Which.* The main class is a whole argument of the command line, the
    kernel says that the executable is a `java` and belongs to the user,
    and the process holds this cache or was started from it. A Gradle
    daemon with another cache is left alone.
  - *Idle takes every sign, and doubt means a build.* The last mark in the
    daemon's own log says idle, and is younger than the daemon. Nobody on
    this Mac is connected to it except a Kotlin daemon. No worker and no
    `gradle` or `gradlew` runs; newer ones start from a jar and do not name
    their class, so the jars count too. The CPU time stands still over two
    seconds, which means under 5 % of a core, because an idle Java takes
    about 1 %. For the Kotlin daemon every Gradle daemon has to be idle. The
    log also has the output of builds: only the mark is looked for, and no
    line of it is kept, shown or logged.
  - *Stopping.* All of it is looked at again after the press, the log and
    the processes last, right before the signal. The start time goes with
    the pid, so a pid that was used again is not hit. SIGTERM once, never
    SIGKILL, then up to 15 seconds of waiting; if one stays, nothing is
    cleared. After that the usual check starts from the beginning, and
    whatever uses the cache then is refused as always.
  - If anything else holds the cache as well, the dialog names it and
    offers nothing: stopping Gradle would not be enough.
- **The cache of photo analysis** is the only entry that is not about a
  developer tool, and the only one in the container of another program.
  `mediaanalysisd` compiles its models into
  `~/Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache`,
  as `<macOS build>/<hash>/<hash>.bundle`, and never removes a copy it
  did not finish, `<hash>.tmp.<number>.bundle`. On one Mac these grew by
  10 GB a day (issue #3).
  - *Which.* Only folders with exactly that shape of name, exactly three
    steps below the fixed folder, each step a real folder of the user on
    the same volume. A finished model, the `model.milhash` beside it and
    every other name are never read or touched. A link at any of these
    names refuses the whole entry, like a link in the place of a cache. A
    copy goes as a whole; the folder it lay in stays, also when empty.
  - *In use.* Each copy for itself, as with `_npx`: one that a program has
    open stays, the others go. Here the services of macOS count, because
    one of them is the writer. A copy also stays when anything in it
    changed in the last ten minutes, by the later of the times its
    content and its entry were written. `mediaanalysisd` runs on and off
    all day and need not hold a file open between two writes. The isolate
    looks at the times again right before it deletes. The dialog says how
    many copies stayed and to try again later, never to close a program:
    nobody can close this one.
  - *Not allowed.* From macOS 14 on, the first look into the container of
    another program may ask the owner, or just fail with "Operation not
    permitted". So the copies are never looked for on the main thread, and
    a look of its own goes ahead of the measuring, see "A question of
    macOS that waits". A refusal is not a missing folder: the row then
    says that macOS did not allow it, has no size and no button, and
    stands first, because nobody knows how large it is. The app never
    opens a folder for itself that was closed to it.
- **The cache of Chrome** (`~/Library/Caches/Google/Chrome`) is the only
  entry that a program uses without showing it. Chrome opens the files of
  its cache when it needs them and closes them again: on one Mac a
  running Chrome with many tabs had a single file of it open. So the
  catalog names Chrome's executable, and the entry is refused while any
  process runs whose executable, asked from the kernel, ends in
  `/Google Chrome.app/Contents/MacOS/Google Chrome`, wherever the app is
  installed. Chrome Beta and Canary have caches of their own and do not
  count. Bookmarks, history and passwords lie under Application Support
  and are not part of the entry.
- **The browsers of Playwright are folders in a folder that is not only a
  cache.** `playwright install` unpacks each download into a folder of its
  own in `~/Library/Caches/ms-playwright`, and Playwright's tools keep
  other things beside them. Playwright MCP kept its persistent browser
  profile there, with everything its user is logged in to: at first
  `mcp-chrome-profile`, later `mcp-chrome-` and seven letters and digits,
  until Playwright 1.61 gave it a folder of its own. `playwright-cli`
  keeps its profiles there to this day, in
  `daemon/<number>/ud-<session>-<browser>`. The row emptied the whole
  folder and called that safe to delete (issue #27).
  - *Only what is downloaded, by name.* The entry is the folders that
    Playwright calls by a kind and a number, `chromium-1260`
    (`DownloadFolders` in the catalog). The kinds are listed one by one:
    every name Playwright's list of browsers has had from version 1.0 to
    1.66, with dashes written as underscores as Playwright writes them,
    and with the mark of a build that is kept for one older macOS, as in
    `webkit_mac14_arm64_special-2251`. Nothing is a download by a pattern
    of letters and digits: a profile is called `mcp-chrome-` and seven
    characters of a checksum, which can be digits only.
  - *Every other name stays*, not counted and not touched, whatever it
    is. Nobody can list everything that may ever lie in that folder, so
    the downloads are listed instead. Playwright's own cleaning decides
    the same way round (`isBrowserDirectory`), by the beginning of a name.
  - *Only a real folder is a download.* A file or a link with such a
    name is passed by like every other name; the link may lead to a
    browser that somebody moved to another disk. The folder they lie in
    is held to everything a fixed folder is held to: as a link, or behind
    one, the clearing is refused, and when it may not be listed the row
    says so instead of a size.
  - *Found when the clearing begins*, not taken from the measuring. What
    appeared since is treated as what it is: a profile stays, a download
    goes. The isolate verifies each folder once more before it deletes.
  - *A download goes as a whole*, with its folder, as Playwright removes
    one itself. The file `INSTALLATION_COMPLETE` in it goes first. By that
    file alone Playwright decides that a download needs no downloading,
    so a clearing that is stopped halfway, or that has to leave a file
    behind, must not leave it. Without it `playwright install` removes
    what is left of the folder and downloads again.
  - *What stays for Playwright itself.* `.links` has one small file for
    every installation of Playwright that uses these browsers, and
    Playwright reads them to remove the browsers that no installation
    needs any more. It is no download and frees nothing; without it the
    next `playwright install` of one project would remove the browsers of
    all the others. Leaving it neither breaks that command nor makes it
    skip a download. `__dirlock` is there while an installation runs.
  - *As a whole or not at all*, as before: while a program uses one of
    the downloads, none is cleared, and the services of macOS do not
    count. A browser that only has a profile of this folder open, such as
    the Chrome of the Mac that Playwright MCP started, keeps no download.
  - *What this rests on.* Playwright's code, read and not run: its list
    of browsers (`browsers.json`) at every version from 1.0 to 1.66, its
    registry (`packages/playwright-core/src/server/registry/index.ts`, and
    the files that were it before) at fifteen of them, the places its
    tools write to from 1.56 to 1.66, and Playwright MCP at five versions
    from 0.0.7 to 0.0.36, before its code moved into Playwright. No
    browser was installed for it.
- **The build cache of Go is 256 folders in a folder that holds more.**
  In `~/Library/Caches/go-build` Go keeps what it built in folders called
  `00` to `ff`, by the first byte of a checksum, and beside them, in
  `fuzz`, the inputs that fuzzing found. No build brings those back, only
  fuzzing again. The row emptied the whole folder (issue #29).
  - *Only what `go clean -cache` removes.* That command takes what is
    called `[0-9a-f][0-9a-f]` in the folder and nothing else but a file
    `log.txt`; `fuzz` has a command of its own, `go clean -fuzzcache`. So
    the entry is the folders called by exactly two hexadecimal digits in
    small letters, found with the mechanism of Playwright's downloads
    (`DownloadFolders.twoHexDigits`). Each has to be a real folder and
    goes as a whole; Go makes all 256 again at its next run. One digit,
    three digits, capital letters: all of that stays, not counted and not
    touched. So does a file or a link with such a name, which Go's own
    command would remove.
  - *What stays for Go itself.* `README`, which says what the folder is.
    `trim.txt`, the time Go last removed what it had not used for five
    days. `testexpire.txt`, the time of the last `go clean -testcache`.
    From Go 1.28 on also `size.txt`, how large Go thinks the cache is, and
    `cache.log` with `cache.1.log` and `cache.2.log`, what was trimmed
    when. `go clean -cache` leaves these files too; from 1.28 on it sets
    the size in `size.txt` to zero and empties `trim.txt`. The app does
    not write into Go's files, so after a clearing the size noted there
    is too large until Go next looks through its cache, which it does
    once a day while it is used. At worst Go trims once sooner than it
    had to, only what such a trim removes anyway, and that look writes
    the true size.
  - *`log.txt` stays*, although `go clean -cache` removes it. Go 1.10 to
    1.12 wrote every use of the cache into it; no later version writes
    it. It is the one thing of that command the row leaves out.
  - *Who uses it is asked of the folder as a whole*, as before. The 256
    folders are one cache: a program that has anything in `go-build`
    open, works there or was started with a path into it keeps all of
    them, also when it is only a fuzz test that names its inputs. Nothing
    of the checks became weaker for it, and the table of open files is
    gone through once, not 256 times.
  - *No file goes first.* Go has no mark that says a folder is complete:
    an entry whose data is missing counts as not cached.
  - *What this rests on.* Go's code, read and not run:
    `cmd/go/internal/clean/clean.go` and `cmd/go/internal/cache` at
    versions 1.10, 1.12 to 1.18, 1.20, 1.21, 1.22, 1.24, 1.25.14, 1.26.12,
    1.27.5 and 1.28rc1.
- **The browser of Camoufox has two folders**, and each is an entry of its
  own. Camoufox was renamed to Camoucat in December 2026, and its packages
  for Python and npm, both called `camoucat`, keep the browser in
  `~/Library/Caches/camoucat` (issue #14). The folder of the old name is
  still used: by `camoufox-js` of npm, which knows no other, by the
  Python package from before the rename, and by the new packages
  themselves for as long as the old folder is there and the new one is
  not. So a Mac can have either, or both.
  - *Not only a cache.* The paid mode, Camoucat Pro, keeps whole browser
    sessions of its owner in the same folder, in
    `pro/profiles/<id>/` with `sessions`, `pending` and `conflicts`. A
    session that could not be synchronised, one whose browser never
    closed, and one of a profile that is not synchronised at all have
    their only copy there, and no download brings them back. The first
    version of this change took the whole folder for the browser and
    called it safe to delete; a review found that before it was merged.
  - *The new row is only `browsers`.* Every build that the new packages
    download lies in `~/Library/Caches/camoucat/browsers`, for Python and
    for npm, and after only that folder was emptied `camoucat fetch`
    brings a build back: the launcher then finds none installed. So the
    entry is that one folder. The sessions, the builds of the paid mode
    (`pro/browsers`), the chosen version (`config.json`) and the mark of
    the layout (`.0.5_FLAG`) lie beside it and are never counted or
    touched. The mark matters: a launcher that finds its folder without
    it removes the whole folder itself.
  - *The old row stays away while the sessions may be there.* The old
    folder cannot be narrowed the same way: versions from before kept
    their one build in the folder itself. And the new packages can put
    `pro/profiles` into it, because they go on using it. So the entry
    names that path (`dataInside` in the catalog), and nothing of it is
    cleared while the path is there. The refusal has a sentence of its
    own, which names Camoucat Pro and the path.
  - *Only a certain "not there" lets the clearing go on.* That is: every
    folder on the way is a real one, and the one the path would lie in
    could be listed and has no such name, in any case of its letters.
    `lstat` alone cannot say it, because it answers "nothing" for what is
    missing and for what it may not look at. A link or a file in the
    place or on the way, and a folder that may not be read, all mean: do
    not clear. A link may lead to a disk that is not connected.
  - *When.* Not when the row is measured: the sessions can appear in
    between. The service looks when the clearing begins and again after
    it has read the programs, and the isolate looks a last time right
    before it deletes; found there, the folder stays as it is and counts
    as left behind. And the deleting passes that path by whatever
    happens after the last look, with everything in it.
  - *Two entries, not one with two folders.* An entry is cleared as a
    whole or not at all, so a browser that runs from one folder would keep
    what was left behind in the other. Its dialog would name a folder that
    may not be there, and one text would have to be right for both. As two
    entries each has its row, its dialog names the one folder that goes,
    and each is a plain fixed folder, held to everything such a folder is
    held to.
  - *The words.* The new row names the commands of the new packages. The
    old row keeps those of the packages that only know the old folder, and
    says that Camoufox has a new name and which commands the new packages
    have, because they may be the ones that fill this folder.
  - *What this rests on.* The packages themselves, read and not run:
    `camoucat` 0.5.12 of PyPI, which is `camoucore` 0.8.3 under another
    name (`Product._user_dir` in `camoucore/product.py` chooses the
    folder, `browsers_dir` in `launcher/multiversion.py` is where a build
    is unpacked, `camoucat fetch` downloads), and `camoufox-js` 0.14.0 of
    npm. The paid mode came with `camoucore` 0.9.0 and is in the
    pre-releases of `camoucat` from 0.5.13 on; what it keeps where was
    read in `camoucore` 0.9.3 and 0.9.4 (`camoucat/pro_profile.py`,
    `pro_update.py` and `pro.py`). No browser was installed for it, and
    nobody here has an account of the paid mode.
- **The old versions of Claude Code** are the only entry that deletes
  single files instead of emptying folders. The installer keeps every
  version as one file of some 300 MB in `~/.local/share/claude/versions`,
  and `~/.local/bin/claude` is a link to the one in use.
  - *Which.* Only regular files of the user in that folder, on the volume
    of the home folder, whose whole name is three numbers with dots
    between them. Every other name, every folder and the folder itself
    are never touched. A symbolic link with the name of a version refuses
    the whole entry, like a link in the place of a cache.
  - *The current version stays.* It is known by following the link with
    `stat`, the only link the Volume code ever follows, and only to learn
    which file it names: the version that is that very file (same device
    and inode) is left out. If the link is missing, leads nowhere, cannot
    be read or leads to a file that is not in this folder, nothing is
    counted and nothing is cleared, and the dialog says so. A link that
    leads elsewhere means another installation is in use, and nobody
    knows what the files here are to it.
  - *A second hard link.* A version that has another name somewhere is
    left out of the size and is not deleted: removing one name of it
    frees nothing. The app bundle beside the versions holds such a name.
  - *In use.* Each version for itself, as with `_npx`: one that runs
    stays, the others go. A session started through the link names only
    the link on its command line, so three signs count: the file is open
    or mapped (`lsof`, which is how such a session is found), a command
    line names it, or the kernel says it is the executable of a process.
    A version also stays when it was written in the last ten minutes,
    because an update writes the new file first and moves the link after.
  - *Deleting.* The isolate runs the whole search again right before every
    file: the folder, the link, and the file, which has to be the very
    one that was checked. A version that became the current one in
    between, got a second name, was replaced under its name or written to
    stays and is counted as left behind.
- **The `Library` folders of Unity projects** are the one entry without a
  fixed place, and so the one exception to the rule that no path comes
  from the interface or a stored file. Unity keeps what it imported and
  compiled in `Library`, several gigabytes per project, and makes it
  again at the next opening. A project can lie anywhere, and the list of
  Unity Hub does not know them all: it was empty on a Mac with two
  projects that had been built.
  - *The exception, and its limits.* The owner chooses the folders to
    look in, with the folder chooser of macOS; the app looks for projects
    only inside them, to a limited depth, and never searches the whole
    home folder. A chosen folder is all that comes from outside the
    catalog. No path of a project does: the tab asks to clear a project
    that the service found itself, and the service goes on with its own
    copy of it. What is chosen is resolved once, so a choice made through
    a link is stored as where the folder really is, as a path relative to
    the home folder. From then on it is held to everything a fixed path is
    held to, at every search and every clearing: a real folder, no link
    anywhere between home and it, the volume of the home folder, owned by
    the user. A stored file is trusted no more than the chooser: only
    what has the shape of such a path is read from it, and the disk is
    asked the rest.
  - *What may not be chosen, and the tab says why.* The home folder
    itself and every folder it lies in, compared as folders and not only
    as names. Whatever lies outside the home folder or on another volume:
    everything this app clears is in the home folder. `~/Library` and the
    Trash with all that is in them: the first holds the data of every
    program, much of it behind a question of macOS, and is itself a
    folder called `Library`; the second needs Full Disk Access. Both in
    any case of their letters, and again as folders. What is not a real
    folder of the user. And a folder that macOS, or the permissions on
    the way to it, do not let the app look at: that is said as what it
    is, never as a folder that is missing.
  - *Desktop, Documents and Downloads may be chosen.* macOS guards them,
    so reading them can bring up its question, "brainrot would like to
    access files in your Documents folder", perhaps not at the choice but
    when the tab is opened after the next start. They are allowed all the
    same, because people do keep their projects there and a tab that
    cannot look there would be of no use to them; because the question
    comes once, names the folder, and follows from a choice its reader
    made in this very tab; and because a no costs nothing: the folder
    then says "macOS did not allow it" beside its name and nothing in it
    is searched. As with the cache of photo analysis, a look of its own
    goes ahead of the search for every chosen folder, so a question that
    waits holds up nothing, not even the search in the other folders; and
    the app never opens a folder for itself that was closed to it. No
    entry of the fixed catalog may point there; that test stays as it is.
  - *What a project is.* A real folder that holds the real folders
    `Assets` and `Packages`, a real folder `ProjectSettings` with the
    regular file `ProjectVersion.txt` in it, and a real folder `Library`
    of the user on the same volume. Every one of them is asked with
    lstat: a link in the place of any of them and the folder is no
    project, or has no `Library` to clear. No file of a project is ever
    read.
  - *The search.* From a chosen folder at most four folders down, through
    real folders of the user on the volume of the home folder. No link is
    followed. Folders whose name begins with a dot are not entered, and
    neither is a photo library, which macOS guards with a question of its
    own. Nothing is looked for inside a project: what lies in it belongs
    to it. So several git worktrees of one project are separate projects,
    each with a `Library` and a row of its own, and worktrees that a tool
    keeps in a hidden folder inside a project are found only when that
    folder is chosen. Four is enough for a folder of repositories with
    worktrees and a `unity` folder in each.
  - *What could not be read is not empty.* A chosen folder that is gone,
    that macOS or its own permissions keep closed, or that is no longer a
    real folder of the user says so beside its name and stays in the
    list. The tab says that it found no project only where it could look
    in at least one folder. A project whose `Library` may not be listed
    has a row like every place that could not be read: it says so where
    the size would stand, has no button, stands first and counts as
    nothing that can be cleared. Asked to clear it all the same, the
    service and the isolate both refuse: the app does not open a folder
    for itself that was closed to it, as it would a read-only folder of
    a cache.
  - *Rows.* One row per project among "Dọn được ngay", by size, called by
    as much of the end of its path as tells it from the others. Each is
    cleared for itself, after the usual question, which names the project
    and its folder and says that Unity makes `Library` again and that the
    next opening is slow. There is no button for all of them, and
    `startClear` refuses the id of the entry.
  - *What goes.* Only what is inside `Library`, by the same isolate code
    as every cache: the folder itself stays, links in it are removed as
    links. `Assets`, `Packages`, `ProjectSettings`, `UserSettings`,
    `Build`, `Logs`, `Temp` and everything else of the project are never
    touched, and neither is a folder that is only called `Library`
    somewhere else. The two databases of `Library`, `ArtifactDB` and
    `SourceAssetDB`, go first, with the files that lock them. A clearing
    that is stopped halfway then leaves files that no database knows,
    not a database that points to files that are gone.
  - *In use.* Refused while any program uses the project, not only its
    `Library`: a file open or mapped anywhere in the folder of the
    project, a working directory in it, or a command line that names it.
    None of these asks for a window, so Unity in batch mode counts like
    Unity on the screen: it holds its lock file and the databases of
    `Library` open, works in the folder of the project, and is started
    with its path. The services of macOS do not count, as everywhere, and
    neither does this app, which may be measuring the project at that
    moment.
  - *By what a file is, not only by its name.* What Unity holds is also
    known by device and inode, which `lsof` prints beside every name: the
    lock file, the folder of the project, `Library`, `Temp`, and
    everything that lies directly in one of these three, the databases
    among them. A program that holds one of them, or works in one, uses
    the project, whatever name was printed and whatever the folder is
    called by now. This is what a wrong reading of names cannot undo; see
    "Names with letters outside ASCII" under "Clearing". Further down a
    file is known by its name alone.
  - *The lock file.* `Temp/UnityLockfile` means that Unity has the project
    open, but Unity leaves it behind when it crashes, and then it must not
    block for good. A lock counts as left behind when all of this holds.
    No program was found that uses the project, the lock file included:
    a Unity that has the project open keeps this file open (what that
    rests on stands under Consequences), and the table of open files
    shows every program of the user. The lock is a
    plain file of the user in a real `Temp` folder of the user: one that
    somebody else made, or that stands behind a link, may be held where
    this app cannot look. And neither the file nor the `Temp` folder
    changed in the last ten minutes, so nobody clears in the minute after
    a crash or while Unity is starting. Otherwise the clearing is refused,
    and the dialog says to close Unity or to try again in ten minutes.
    The lock is looked at before the programs are read, and the isolate
    compares it once more: a lock that appeared or changed in between
    means that Unity is opening the project, and nothing is deleted. The
    app never opens, changes or removes the lock or anything else in
    `Temp`.
  - *Right before deleting* the isolate asks everything again, with the
    folders that are chosen at that moment: the folder the project was
    found in is still chosen and still passes every check; the project
    lies in it no deeper than the search goes, behind no hidden folder
    and inside no other project, so it is what a new search would find;
    every folder between home and it is a real folder of the user; it
    still is a Unity project; and the project and its `Library` are the
    very folders that were found, by device and inode. The home folder is
    never a project, whatever lies in it, and `~/Library` is never the
    `Library` of one: both are refused by what they are, apart from every
    other check, and a test makes a home folder that looks like a project
    to prove it.
  - *What is kept.* The chosen folders, relative to the home folder, in a
    file of their own beside the stored measurement; "Xoá toàn bộ dữ
    liệu" removes both. Names, paths and sizes of projects are kept in
    memory only, like the names of images: they say what somebody works
    on. The stored measurement has what all the rows take up together,
    under the id of the entry, so that the headline is right at once; the
    projects are looked for again every time the tab opens. Nothing about
    a project is written to the log, only the kind of an error.
- **The large folders of `/private/tmp`** are only shown: the app cannot
  know whether a script still needs one, and macOS removes files there
  itself once they were not read or changed for three days
  (`/usr/libexec/tmp_cleaner`). The row stands in "Cần bạn xem trước" and
  counts the direct subfolders that belong to the user, are real folders
  on the volume of `/private/tmp` and take up 50 MB or more; files that
  lie in the place itself are not listed. The opened row lists them by
  name, each with "Mở trong Finder". These names may say what their owner
  works on, so like the names of images they are kept in memory only: the
  stored measurement has the sum, and when the tab opens with a fresh
  stored measurement, this one row is measured again to have them. The
  Finder is only ever asked for a folder that the service found itself and
  that still is a folder of the user; no name comes from the interface.
- **Apple Intelligence** is advice, not a place to clear. macOS keeps the
  models in `/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_GenerativeModels`
  and `…_UAF_FM_Visual`, about 10 GB together, and protects them; only
  macOS removes them, after its owner has turned Apple Intelligence off,
  and then not at once but when it needs the space. So the app measures
  the two folders and, from 1 GB on, shows their size in a part of its
  own below both groups, with where the switch is, what stops working, a
  button that opens that page of System Settings
  (`com.apple.Siri-Settings.extension`), and the sentence that the number
  may stay the same for a while. The size is never part of what can be
  cleared.
  - *Without Full Disk Access there is no size.* macOS tells every app
    that the two folders are there (`lstat`), but lets only one with Full
    Disk Access list them or open anything in them; every other one gets
    "Operation not permitted", without a question. This was tried from an
    app without any permission, started with `open`. A terminal with Full
    Disk Access reads them, which hid it at first. Nothing else gives the
    size either: `getattrlist` has only the folder's own length, the
    folders keep no statistics about what is below them, and their catalog
    cannot be opened.
  - *What is shown then.* The same part with the same button, without a
    number, and a sentence that says that macOS does not let the app look
    inside. That the folders are there does not prove that the models
    still are, for instance after the switch was turned off. So that
    sentence says what holds while Apple Intelligence is on and what holds
    once it is off, and the sentence about the number is left out. The app
    never asks for Full Disk Access; where it has it anyway, everything is
    as above.
  - *Hiding it.* The folders are there whether Apple Intelligence is on or
    off, and macOS removes the models only when it needs the space. So
    without Full Disk Access the advice stood there for good, also for
    somebody who had followed it (issue #12). The card has a last button
    that hides it. One line then stands in its place, says that it is
    hidden and brings it back. The card with a size has the button too:
    its number may stay for a while after the switch was turned off.
  - *Where that is kept.* As the id of the entry in the stored
    measurement (`hidden` in `volume.json`): it is a choice and no
    measuring, but kept there it holds after a new start, and "Xoá toàn bộ
    dữ liệu", which removes that file, brings the advice back. A file from
    before has no such value and is read as before, and a measurement in
    which nothing is hidden is written as before. A value that is not a
    list of ids of advice counts as not hidden, and the rest of the file
    is still read: showing advice once too often loses nothing.
  - *Only advice.* A place that can be cleared, or that its owner should
    look at first, is shown whatever that list holds, and the service
    refuses to hide one. Hidden advice that there is no reason for, on a
    Mac without the folders or a macOS without the switch, has no line
    either.
  - *Which versions.* macOS 27 has no such switch any more, and before
    macOS 15
    there was none, so there the folders are not measured and a size or a
    refusal from before is dropped; a version that cannot be read counts
    as without. The version is asked from the kernel
    (`kern.osproductversion`), because what Dart knows about the system is
    a sentence in the language of the Mac, and a program built for an
    older macOS may be told an older number there.
  - The names of the page and of Writing Tools are those of macOS 15.3,
    read from its own files, and follow the language of the Mac.
- **A folder that may not be listed is not an empty one.** Measuring used
  to pass by every folder it could not list, so a place that macOS keeps
  closed was stored with the few bytes of its empty-looking folder, and
  its row went away without a word. A refusal ("Operation not permitted"
  or "Permission denied") now adds no number, not even zero. When none of
  the folders of an entry gave a number and one of them was refused, the
  entry is stored as unreadable: its row says that macOS did not allow
  it, has no size and no button, and stands first. This holds for every
  kind of entry: plain folders, the folder of the versions of Claude Code
  (where clearing then says so too), `/private/tmp` itself, and the
  folders of the models, for which a refusal anywhere below counts,
  because a sum of the rest would be a number that is too small. In the
  caches under the home folder a folder further down that cannot be
  listed is still only left out: the rest is worth showing and clearing.
  Only the container of photo analysis has the sentence about allowing
  access; every other row says no more than that it could not be read.
- **A question of macOS that waits.** macOS asks its owner before it lets
  an app into the container of another program ("brainrot would like to
  access data from other apps") or into Desktop, Documents and Downloads.
  Until the answer is there, whoever looks into such a place waits in the
  kernel, in `opendir` or already in `lstat`, and a thread that waits
  there cannot be stopped: `Isolate.kill` takes effect only once the call
  returns. The tab used to say "measuring" for as long as the question
  was open, with the button that measures again greyed out, and nothing
  told its reader that macOS was waiting for them behind some window
  (issue #7).
  - *A look of its own.* Before an entry with such a place is measured,
    searched or cleared, a small isolate looks at the place once, the way
    the measuring would: every step on the way with `lstat`, then the
    listing (`firstLook`). It does nothing with what it sees. Only when it
    is back does anything else look there, and by then macOS has said yes
    or no and keeps to it, so the measuring meets a place that is open or
    closed and never one that holds it. The places are the fixed folder
    of the cache of photo analysis and each folder chosen for Unity
    projects.
  - *It looks nowhere else.* The look holds the folder to the check that
    the measuring or the search begins with, the one of a fixed path for a
    place of the catalog and the one of a chosen folder for a chosen
    folder, and lists it only when that check passes or finds it missing.
    Missing may be a folder that macOS did not even let `lstat` see, and
    the listing tells the two apart, as it does for the measuring. A link
    in the place of the folder or on the way to it, somebody else's
    folder, another volume or a protected folder is never listed. A
    chosen folder becomes a link when its projects move to another disk;
    the search always stopped there, and the first version of the look
    did not: it listed what lay at the other end. A review found that
    before it was merged.
  - *Waiting is told by time.* No call says that macOS shows a question.
    A look at a folder of this Mac takes no time, so one that has not come
    back after two seconds counts as waiting for the owner. Should a look
    only have been slow, the tab corrects itself the moment it is back.
  - *What the tab does meanwhile.* The entry gives up its turn: the other
    places are measured, the round ends, "Đo lại" works. Its row stands
    first and says "macOS đang hỏi bạn" where the size would stand, has
    no button, and opened it says what macOS asks and that the question
    may be behind another window. A chosen folder says the same beside
    its name, and the other chosen folders are searched without it.
  - *One look per place.* While a look is out, measuring again, leaving
    the tab and coming back start no second one: it would only wait
    beside the first. When the look is back, whatever the answer, the
    entry is measured at once, or when the tab opens again if it was
    closed, also when everything else is still fresh.
  - *What is stored.* A size or a refusal from an earlier run of the app
    says nothing any more once macOS asks, and is dropped, also from what
    is stored. In its place the stored measurement names the entry as one
    it has no answer for (`unanswered` in `volume.json`). An entry without
    a size is otherwise a folder that is not there, and that one was
    looked at; this one was not. A tab that opens on a measurement that
    is still fresh looks again at what has no answer in it, and at
    nothing else: when the answer came behind a closed tab, and when the
    app was started again in between, where macOS asks anew. Any answer
    takes the entry off that list: a size, nothing there, or a refusal.
    So a folder that is absent, small or refused is never looked at again
    for this reason. The first package of this change stored no such
    note and kept only in memory that an answer was owed. On a real Mac
    the row was then gone after quitting with the question open and
    opening the app again within the hour: nothing said that the place
    had not been looked at, no question came, and the total left it out.
    A file from before the note has none and is read as before, and a
    measurement in which everything has its answer is written as before.
  - *The note is written again.* Not only when macOS begins to ask, but
    by every measuring that comes to the place while it still asks. At
    first it was written once (issue #18). "Xoá toàn bộ dữ liệu" removes
    the stored measurement, and the note with it, while the look stays
    out. The tab that opened next made a new measurement, was told at
    once that macOS was asking, and ended with its time and without the
    note. After a quit, or an answer that came behind a closed tab, the
    place then looked like a folder that is not there, and its row stayed
    away until the next measuring.
  - *Clearing.* A clearing of the copies takes the same look first, before
    any of its checks; none of them is left out or done earlier for it.
    While macOS asks, the dialog says so instead of "checking". Calling
    it off ends the clearing there, before it has looked at anything, and
    frees the other rows; the look itself stays out.
  - *After a no.* The row says that macOS did not allow it, as before, and
    opened it now says what can be done. macOS keeps both answers only
    for as long as the app runs: on macOS 15.3 its record of them names
    the process, and Apple says of a yes that it holds "until it exits".
    So: quit the app, open it again, press "Đo lại", and macOS asks
    again. System Settings has no switch for this question alone; its
    list of privacy pages has none on macOS 15.3. The one switch that
    opens the folder is Full Disk Access, which opens everything else
    macOS protects as well. The row names it, because that is the answer
    to "where can I change this", and says that the app does not need
    it. There is no button that leads there: the app never asks for that
    access.
  - *What the question says.* Under its own words, "brainrot would like
    to access data from other apps", macOS shows the reason that the app
    gives for it (`NSAppDataUsageDescription`). When the app gives none,
    as it was until issue #17, macOS puts a general sentence of its own
    there: "Keeping app data separate makes it easier to manage your
    privacy and security." The reason has two sentences: the app
    looks into the cache of photo analysis to measure the unfinished
    copies left behind there, and clears them only when asked; they hold
    no photos or documents. "Only when asked" stands there because "to
    measure and clear" alone could be read as: allow, and they are gone.
    The words are those of the tab and are kept with them in `lib/i18n`
    (`volume.askingReason`), but macOS does not read them there. It reads
    the app on the disk: `InfoPlist.strings` in the folder of a language
    (`vi.lproj` and so on, built in by the Xcode project), and
    `Info.plist` when it finds none. A test holds these files to the
    texts and to the project, and the package script refuses an app that
    lacks one of them.
  - *In the language of the Mac.* macOS chooses the file by the languages
    of the Mac, not by the language chosen in the app, which it does not
    know. So an app set to Vietnamese on an English Mac has an English
    reason under the English question, and that fits: the question is of
    macOS. A Mac in a fifth language gets English, the language the
    project names for that, and `Info.plist` has the English text too.
  - *Only this question.* The key is for the data of other apps. The
    questions about Desktop, Documents and Downloads, which a folder
    chosen for Unity projects can bring up, have keys of their own and
    still show no reason.
  - *Quitting.* A look that waits also kept the app from ending. The data
    was stored, and then the Flutter engine waited for the isolate for
    good (`applicationWillTerminate`), until somebody killed the app. Now
    whoever lets the app end starts a clock first, natively and off the
    main thread, that ends the process three seconds later
    (`QuitDeadline.swift`): `applicationShouldTerminate` where it answers
    yes, which is after Dart has stored everything or after its two
    seconds are up, and the quit button of the panel after its own
    storing. Never before that, so nothing is lost by it.
- **The home folder is a constructor parameter.** The app passes
  `$HOME`; every test builds a temporary home and the real clearing code
  runs against it. Under `FLUTTER_TEST` the shared service refuses to
  know a home at all, and `BRAINROT_VOLUME_READONLY=1` refuses every
  clearing, so a test build cannot delete anything even by mistake.
- **Measuring** (lstat over dart:ffi, in isolates, two at a time): the
  allocated blocks of each file, each hard link once, links never
  followed, other volumes never entered. Only when the tab opens or "Đo
  lại" is pressed, never on a timer; the last result is stored — ids,
  sizes and times only, the ids it has no answer for because macOS was
  still asking and the ids of the advice its owner hid, no file names —
  shown at once, measured again in
  the background when older than an hour, and rows fill in as they
  finish. Leaving the tab kills the measuring isolates. Places under
  50 MB or missing stay out of the view. "Xoá toàn bộ dữ liệu" deletes
  the stored measurement and the list of folders chosen for Unity
  projects, and touches no cache and no project.
- **Clearing, in this order.** The id must name a clearable entry; one
  clearing at a time. Every folder is verified: really a folder, no
  symbolic link anywhere between home and it, same device as home,
  owned by the user — one bad folder refuses the whole entry. Then, right
  before deleting, what is in use: one system-wide `lsof` for open files,
  mapped files and working directories, and one `ps` for programs started
  from there. `ps` is needed because node and python read a script and
  close it; for the MCP servers that run from `_npx`, `lsof` alone finds
  nothing. For `_npx` the environment is read as well, since a server may
  overwrite its command line but its PATH still names the package.
  macOS's own services do not count, except in the cache of photo
  analysis: Notification Center holds a file of
  Playwright's browser open for good, and nobody can close it. They are
  known by their executable under /System/Library or /usr/libexec, asked
  from the kernel (`proc_pidpath`), because lsof and `ps -o comm=` repeat
  whatever a program calls itself. Tools in a bin folder there, such as
  Ruby, and unknown executables do count.
  Command lines may carry secrets, so they are only searched for the
  folder's path and the names of Gradle's programs, never kept, shown or
  logged. Anything in use refuses the
  entry and names the programs; for `_npx` only the subfolders nobody
  uses are cleared. If either tool fails, nothing is cleared.
  - *Names with letters outside ASCII.* An app that macOS starts has no
    `LANG` and no `LC_` variable. `lsof` and `ps` then write every such
    letter in a notation of their own: "Dự" is `D\xe1\xbb\xb1` in `lsof`
    and `DM-aM-;M-1` in `ps`. Names were compared as text, so a program
    that used a folder with such a name was not seen at all, in a project
    of Unity or in a cache under a home folder with such a name. From a
    terminal, which has a locale, it never showed. Both tools now run
    with `LC_ALL=en_US.UTF-8`, whatever the app was started with, and
    this holds for every entry.
  - *What `lsof` prints is read back.* Also with a locale `lsof` writes a
    backslash twice, five control characters with a backslash, and every
    byte it holds to be unprintable as `\x` and two hex digits. That
    notation is taken out again, so the name is right with and without a
    locale. The other control characters come as `^A` and so on, which
    cannot be told from a caret and a letter; the path is written the
    same way before it is compared, so such a folder is known again and
    at worst one too many is refused. `ps` writes tab and newline as
    three octal digits and a backslash as it is; both readings are
    searched.
  - *The path as the kernel spells it.* `lsof` prints a path in the
    letters the disk has, upper or lower case and one form or the other
    of an accented letter, whatever a program asked for. The app may have
    another spelling: a chosen folder that was renamed afterwards so that
    only the case differs is still found under the stored name. So every
    path is also compared in the spelling the kernel gives (`realpath`),
    taken only when it leads to the very folder that was verified.
  - *Device and inode.* `lsof` is asked for both (`-F pcfDin`). The
    folder or file of an entry is known by them under whatever name:
    each cache folder, each old version of Claude Code, and for a project
    of Unity what is listed there. A version of Claude Code that runs
    under a second name is found this way, too.
  - *A line that cannot be understood.* If `lsof` or `ps` prints a line
    that is not what they write, such as a field that was not asked for,
    a number that is none, or a notation `lsof` does not have, the whole
    answer counts as not read and nothing is cleared, as when the tool
    fails. A line ends at a newline and nowhere else. `ps` writes a line
    separator and a paragraph separator (U+2028, U+2029) as they are,
    and at first a command line with one of them counted as a line that
    cannot be understood: nothing could be cleared for as long as that
    program ran (issue #15).

  The user
  confirms in a dialog that names the entry, the size, the place and
  what gets slower, says it cannot be undone (really deleted, never the
  Trash — the Trash would free nothing), and keeps the focus on the
  safe button. The deletion runs in an isolate, checks everything
  again, leaves a folder alone that is no longer the one it checked,
  deletes contents rather than the folder itself, removes links as links,
  chmods the read-only folders of the Go module cache, skips other
  volumes, counts and passes by what will not go, reports progress and
  obeys a stop. Afterwards the freed space is the growth
  in `df`'s free space — shared files free less than they measure, so
  every size in the list reads "khoảng".

## Alternatives

- A disk browser with a delete button, like DaisyDisk: needs Full Disk
  Access, and one wrong click loses work. Rejected.
- Only listing, without clearing: the point is to get space back, and a
  list alone would send its readers to `rm -rf`.
- The tools' own commands (`go clean`, `npm cache clean`,
  `docker system prune`): each has its own flags, failure modes and
  surprises (OrbStack starts for any docker command), and some caches
  have no owning tool installed. Deleting verified folder contents is
  one behaviour, testable once.
- Finding Unity projects without asking: the list of Unity Hub misses
  projects, as said above. A walk through the whole home folder reads
  everything its owner has, takes minutes, and runs into every question
  macOS can ask. Spotlight knows where the files called
  `ProjectVersion.txt` are, but only where it indexes, and its answer
  would be one more path from the output of a tool.
- Remembering the chosen folders as security-scoped bookmarks, which
  follow a folder that is moved or renamed: they are for sandboxed apps,
  and a path that changes by itself is the opposite of what the checks
  want. A folder that moved is said to be gone, and is chosen again.
- Clearing the `Library` of every project with one button: the price is
  paid per project, at its next opening, so the question is asked per
  project.
- Reading `ProjectVersion.txt`, to show which Unity a project is for: a
  nice word in the row, but the rule that no file of a project is read
  is worth more.
- `du` and Finder sizes: `du` forks a process per folder and reports in
  blocks anyway; lstat over ffi gives the same numbers, plus the owner,
  device and link facts the safety checks need.
- Native Swift for measuring and deleting: faster to walk, but the
  clearing code would live where flutter test cannot reach it, and this
  feature is exactly the one that needs its edge cases tested.

## Consequences

- Sizes are allocated blocks with hard links counted once, so they can
  differ from Finder's logical sizes; freed space is reported from
  `df`, which purgeable APFS space can make look smaller than the list
  promised. The words around the numbers say "khoảng" for this reason.
- `lsof` as the user cannot see into other users' processes; a root
  process holding a user cache open would not be seen. User caches held
  by root processes are rare, and the price of a miss is a tool
  re-downloading, not lost data. macOS also hides the environment of its
  own programs, but not that of node.
- The check happens moments before deleting, not during it. A program
  that starts in between can still lose files of its cache.
- Dart deletes by path, not relative to an open folder. Another process
  of the same user that swaps folders at the right microsecond could in
  theory still redirect a deletion; the check after each listing makes
  that window as small as it gets without native code.
- Several unused images that share their data only with each other are all
  left out of the list, although deleting all of them would free it. Once
  only one of them is left, its size becomes its own and it is listed.
- Between the last look at an image and Docker's deleting it lie a few
  milliseconds in which a finished build could move the name to a new
  image. The API has no request that prevents this for a name: one by id
  is refused for an image with several names, and skips the check for
  containers that mount the image.
- The answers of Docker are read in the form of its newest API version. If
  a later Docker drops the lists that are read here, the row disappears.
- A uv environment that runs all day keeps its cache from being cleared
  until it is closed.
- A build that begins in the few milliseconds between the last look and
  the signal is stopped with its daemon; Gradle then says that the daemon
  disappeared, and the build has to be started again.
- A shell counts as a user of a cache while its command line names the
  folder, so a script that works in `~/.gradle/caches` leads to the plain
  refusal. That is on the safe side.
- Some build tools keep a worker of Gradle alive between two builds. That
  counts as a build, and the button does not appear until it is gone.
- A cache the catalog does not know is not shown. New entries are one
  catalog line, two strings and a test run.
- A clearing empties a folder and leaves the folder itself. So after the
  old folder of Camoufox was cleared, the new packages still find it and
  download the browser into it again; the folder of the new name is only
  made on a Mac that has neither. The database that the launchers of
  Camoucat share, `~/Library/Caches/camoucore`, is not in the catalog.
- With `GOCACHE` set, Go keeps its build cache in another folder, which
  the tab does not know. A file that a later Go puts into a folder of the
  cache goes with it; a folder with another name that a later Go adds
  beside them stays and is not counted.
- A kind of download that a later Playwright adds is not known before it
  stands in the list: its folder stays and is not counted. So does the one
  folder that version 1.10 alone named with dashes, for macOS 10.14.
- With `PLAYWRIGHT_BROWSERS_PATH` Playwright downloads into another
  folder, which the tab does not know. Playwright for Python, Java and
  .NET run the same program and use the same folder and names.
- In a download Playwright writes the unpacked browser and two marks,
  never a profile: a browser gets the folder its caller names, or a
  temporary one. Somebody who names a folder inside a download as the
  place of a profile loses it with the download, as before.
- An installation of Playwright that runs at the moment of a clearing is
  only noticed by the files it has open. `__dirlock` is not looked at: a
  crash leaves it behind, and it would then refuse every clearing.
- The old row of Camoufox shows its size and its button, and counts as
  clearable, also while sessions of Camoucat Pro are in its folder. Only
  the press on "Dọn" says that nothing is cleared, and why. To say it in
  the row beforehand, the measuring would have to note it, as it notes a
  folder that could not be read.
- What Camoucat keeps in its folder beside `browsers` is not counted and
  not cleared, also where it could be: the builds of the paid mode, the
  list of releases, generated font settings, and a build that somebody
  put into the folder itself.
- That the sessions lie in `pro/profiles` is what `camoucore` 0.9.3 and
  0.9.4 do. A later version that keeps them elsewhere in the old folder
  would not be known, and the old row would be cleared with them.
- Opening the tab can bring up a question of macOS now, because the cache
  of photo analysis lies in another program's container. Whoever says no
  sees a row that says so, and nothing else changes. macOS asks again in
  every run of the app, because it keeps the answer only until the app
  quits.
- That macOS is asking is concluded from a look that takes longer than two
  seconds. A Mac that is so busy that a look takes that long says "macOS
  is asking you" for a moment, about a folder nobody is asked about.
- A look that waits for an answer that never comes stays for as long as
  the app runs, one thread per place. It costs nothing while it waits.
- Quitting takes up to three seconds longer while such a look is out, and
  the process then ends without what a normal end runs last. Everything
  the app stores is stored before that.
- Seen on a real Mac (macOS 15.3.1) with a package of this change, the
  real question of macOS open and nobody answering it: the row says that
  macOS is asking and explains it when opened; the other rows are
  measured; "Đo lại" works; a day without records has the way to the
  Volume tab; and quitting while the question is open ends after about
  3.4 seconds, with the data stored and without a crash report.
- Seen there since, with the package that stores the note (the closing
  comment of issue #7). Quit with the question open and opened again at
  once: the row comes back and macOS asks again. After "Don't Allow": the
  row says that macOS does not allow it; "Đo lại" does not bring the
  question back; quitting, opening the app and measuring again does, as
  the row says. After "Allow": the size is that of `du`, to the byte.
- Seen there as well, with the package of d80503d, the same tree as
  80fc937 (the closing comment of issue #17): the question of macOS
  shows the reason, in English, the first language of that Mac.
- A dialog of macOS stays on the screen after the app that caused it has
  quit, and the question of the next run waits behind it. So an old
  dialog may have to be answered before the new one shows.
- Not seen in a build: "Dọn" pressed while macOS asks, which is the
  dialog of a clearing that meets the question; quitting with the button
  of the panel in the menu bar while the question is open; a chosen
  folder that macOS asks about; "Xoá toàn bộ dữ liệu" while macOS asks
  and what the tab shows afterwards (issue #18); and the reason in the
  question in the three other languages. For the first four there are
  only the tests, in which a file stands in for the question. For the
  languages there are the tests of the files and a look into the
  package: all four files are in `Contents/Resources`, letter for
  letter. On macOS 27 the way to give an app access may differ: from
  27.3 on, Apple describes a choice of single protected folders under
  Full Disk Access.
- Between quitting with the question open and the next start, the stored
  measurement has no row for that place. The tab that opens next looks
  again at once, so the row is back as "measuring" and then as asking,
  measured or refused.
- A copy that `mediaanalysisd` began more than ten minutes ago and will
  still write to, without having a file open in it, is deleted under it.
  The price is that macOS compiles that model once more.
- The shape of the names is the one of macOS 15.3. If a later macOS names
  its unfinished copies differently, the row stays away and nothing is
  cleared.
- The link that says which version of Claude Code is in use is read by
  path, like everything else. A program that moves it in the instant
  between the last look and the deletion can still lose that version;
  the ten quiet minutes cover an update, which is the one program that
  moves it.
- A version of Claude Code that an update is still downloading under
  another name is not seen at all, and the shape of the names is the one
  of Claude Code 2.1. If a later installer names its versions
  differently or keeps them elsewhere, the row stays away and nothing is
  cleared.
- Chrome installed under another name, or a Chromium that was told to use
  Chrome's cache folder, is not recognised by its executable; then only
  the open files protect the cache, as for every other entry.
- Opening the tab walks through the user's folders in `/private/tmp`
  every time, also when everything else is shown from the stored
  measurement. Large files that lie directly in `/private/tmp` are not
  shown.
- The advice about Apple Intelligence rests on two folder names of
  macOS 15. On a Mac where macOS keeps the models elsewhere, nothing is
  said.
- Without Full Disk Access, which is how nearly every Mac runs the app,
  the advice about Apple Intelligence has no size and does not go away by
  itself: it is shown for as long as the two folders are there, which may
  well be after the switch was turned off and macOS has removed the
  models. Its words are chosen to stay true then. The app could see how many entries
  the folder inside each has, by its link count, but it does not build on
  the layout of a folder that belongs to macOS. Its owner can hide the
  advice, see "Hiding it"; the app itself still does not know whether the
  switch is on.
- The app does not ask macOS whether Apple Intelligence is on. Apple
  documents a call that says so from macOS 26 on:
  `SystemLanguageModel.default.availability` of the Foundation Models
  framework, with the reason `appleIntelligenceNotEnabled`. It is not
  used here. Its pages name no permission for it, but nobody has tried it
  from an app without Full Disk Access; it needs the SDK of macOS 26 to
  build; and macOS 15 has no such call. What Image Playground has there
  (`ImagePlaygroundViewController.isAvailable`) says whether the Mac can
  make images, not whether the switch is on.
- One of the user's own folders in `/private/tmp` that cannot be listed
  is not among the large ones: nobody knows its size.
- A Unity project that is not made of real folders is not seen: a copy
  whose `Assets`, `Packages` or `ProjectSettings` are links to another
  project, as some tools make for a second player, or one whose
  `Library` is a link to another disk. Neither is a project deeper than
  four folders below a chosen folder, or behind a hidden one; its folder
  can be chosen itself.
- A terminal that stands in the folder of a project, or an editor with
  one of its files open, counts as using the project, although only
  Unity is harmed by a `Library` that disappears. That is on the safe
  side, and the dialog names the program.
- A Unity that runs where the table of open files cannot look and whose
  lock file the user made is not seen once the lock has stood for ten
  minutes: started by root over a lock that a crash had left, or inside
  a virtual machine that shares the folder without keeping the file
  open on the Mac. Such a Unity loses its `Library` under it and has to
  import the project again; what was not saved in it may be lost.
- Unity that starts in the instant after the last look at the lock file
  finds a `Library` that is being emptied. It has nothing unsaved yet and
  imports the project again.
- What a running Unity shows in the table of open files was not watched
  for this change: no project was opened for it. That Unity keeps
  `Temp/UnityLockfile` open rests on its program file for macOS, version
  6000.7, which has the name of the lock beside the message that another
  Unity has the project open and uses the file locks of the system, and
  those hold only while the file is open. The rule does not rest on that
  alone: a working directory in the project, the open databases of
  `Library` and the command line are signs of their own.
- What remains of reading names. A file more than one step below the
  folder of a project, its `Library` or its `Temp` is known by its name
  alone. With the notation of `lsof` read back and the path spelled as
  the kernel spells it, no name is known that would still be missed on
  the disk of a Mac, whose names are valid UTF-8. Two things are treated
  as the same that are not: a control character and a caret with a
  letter, which can only refuse one clearing too many. And a file deep in
  a project that a program opened under a second name outside it (a hard
  link) is printed under that name and not found; for the lock file and
  everything directly in the three folders, device and inode find it.
  And `ps` does not write every character as it is, also with a UTF-8
  locale. One that the locale does not know as printable comes as the
  number of the character, in the notation `ps` has for bytes, and that
  is not read back. On macOS 15.3.1 these are some symbols such as ⚔
  (U+2694, printed as `-&M^T`), the joiner inside emoji such as 👩‍💻
  (U+200D, `\040^M`), the skin tones of emoji, and newer emoji such as
  🧑 (U+1F9D1) and 🫠 (U+1FAE0); on macOS 26.7.3, of those tried
  there, only the joiner was left. So a command line that names a
  folder with one of them in its name is not matched (issue #15). `lsof`
  writes the same characters byte by byte, which is read back, so a
  program that works in such a folder or has a file of it open is found
  as before.
- A command line is whatever somebody typed. A program that was started
  with the folder of a project written through a link, from where it
  stood, or with an accented letter in another form than the disk has
  it, is not found by its command line. It is found by its working
  directory and by what it has open, which is why those count by device
  and inode.
- `en_US.UTF-8` is taken to be on every Mac. On one without it `lsof`
  would be read all the same, because its notation is taken out again;
  `ps` would write letters outside ASCII in a notation that is not read,
  and only the command line would be missed.
- Nobody has checked how Unity reacts to a `Library` whose clearing was
  stopped halfway. The two databases go first so that Unity finds none
  and imports the project from the beginning, instead of trusting a
  database whose files are partly gone. That it does so is what the
  manual says of a missing `Library`; a half-empty one was not tried,
  and no project was opened for this change.
- Opening the tab searches the chosen folders and measures every
  `Library` in them, each time, because nothing about the projects is
  stored. With large projects that takes some seconds, in an isolate.
- If the owner says no when macOS asks about Desktop, Documents or
  Downloads, a folder chosen there stays in the list as "macOS did not
  allow it" until it is taken off or the answer is changed in System
  Settings. Whether macOS asks at all for a folder that was chosen in
  its own folder chooser, and when, has not been tried in a build.
- The folder chooser of macOS says "Cancel" in the language of macOS
  for this app, while the message and the button that chooses are in the
  language of the app.
- The page builds afresh on every visit (staysAlive is false), so the
  chosen tab lives in `BackgroundTabs.current` for as long as the app
  runs, like a zoom level.
