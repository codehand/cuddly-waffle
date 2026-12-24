

# 🧠 Cuddly Waffle - Digital Wellness App

<div align="center">

  **A macOS app that shows where the time at your Mac goes**

  [![Flutter](https://img.shields.io/badge/Flutter-3.32+-blue.svg)](https://flutter.dev/)
  [![macOS](https://img.shields.io/badge/macOS-12.0+-green.svg)](https://www.apple.com/macos/)
  [![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

  ![The Day view, with made-up data](./test/ui/goldens/day_normal_1000.png)

</div>


## 🌟 Overview

Cuddly Waffle records which app is in front and draws each day as one strip: blue for work, orange for distraction, grey for everything else. From there you can set limits and reminders, or start a focus session. The interface speaks Vietnamese, English, Japanese and Russian, and the app calls itself `brainrot` in the menu bar and in System Settings.

Everything stays on your Mac. The app has no account and makes no network connection. The images here show made-up data.



## ✨ Current Features

### Day
The working time and the time at the Mac in one sentence, the strip of the day, every app with its time, and the health score. Click a part of the strip to see its apps, move an app to another group, or set a limit. The arrows lead to earlier days.

### Week and Month
<img src="./test/ui/goldens/week_1000.png" width="49%" alt="The Week view"> <img src="./test/ui/goldens/month_1000.png" width="49%" alt="The Month view">

The last seven days under each other, with the two hours in which you work most; and a calendar in which every day has its working time and a small strip. Click a day to open it.

### Focus
<img src="./test/ui/goldens/focus_chooser_1000.png" width="49%" alt="Choosing a session"> <img src="./test/ui/goldens/focus_run_1000.png" width="49%" alt="A running session">

Sessions of 25 or 45 minutes, one or two hours, or any other length. You choose which apps count as a distraction. No app is blocked; opening one of them lowers the score of the session. Sessions can be planned for later today or tomorrow.

### Apps and rules
<img src="./test/ui/goldens/rules_normal_1000.png" width="49%" alt="The table of apps and rules">

One row for each app: its group, its limit per day, when to remind you, and its time today. Below the table: pausing the recording, how long without a key or mouse counts as being away, notifications, the language, and deleting everything that was recorded.

### Running in the background
<img src="./test/ui/goldens/background_1000.png" width="49%" alt="The apps running in the background">

One line under the apps of the day says how much runs although you are not using it; it opens the full list. Every running app with its helpers, virtual machines and system extensions: how long it ran unseen today, the CPU time and the memory that costs, with a mark on the apps that were not in front at all. It only shows — nothing is quit or disabled, and none of it counts as screen time.

### Menu bar and notifications
The menu bar shows today's working time, or the time left in a session. A click opens a small panel with the strip and a button for 25 minutes of focus. While the window is in front, reminders and limits appear in it; otherwise they are macOS notifications.



## 🚀 Future Features (Roadmap)

### 🤖 **Enhanced AI Integration**
- **🧠 Real AI Models** - Integration with OpenAI/Google AI for advanced insights
- **💬 Natural Language Coaching** - Conversational AI wellness coach
- **🔮 Predictive Analytics** - Advanced forecasting of usage patterns and health trends

### 👥 **Social & Community**
- **🤝 Friend Challenges** - Compete with friends on wellness goals
- **🌐 Community Leaderboards** - Global and local wellness competitions
- **📱 Social Sharing** - Share achievements and milestones
- **👨‍👩‍👧‍👦 Family Accounts** - Manage digital wellness for family members

### 🔗 **Integrations & Sync**
- **☁️ Cloud Sync** - Sync data across multiple devices
- **📱 iOS Companion** - iPhone/iPad companion app
- **⌚ Apple Watch** - Quick stats and focus session controls
- **🔗 Third-party APIs** - Integration with productivity tools (Notion, Todoist, etc.)

### 📊 **Advanced Analytics**
- **📈 Detailed Reports** - Weekly/monthly wellness reports with insights
- **🎯 Goal Tracking** - Advanced goal setting and progress tracking
- **📊 Comparative Analysis** - Compare your habits with anonymized community data
- **🔍 Deep Insights** - Machine learning-powered behavior analysis



## 🚀 Quick Start Guide

### 📋 **System Requirements**
- **macOS**: 12.0 (Monterey) or later
- **RAM**: 4GB minimum, 8GB recommended
- **Storage**: 100MB free space
- **Permissions**: Device Control and Data Access (Accessibility before macOS 27), and Automation for System Events, to see which app is in front

### 📥 **Installation**

There is no finished app to download; you build it on your Mac. This needs Flutter and Xcode with an "Apple Development" certificate (Xcode > Settings > Accounts > Manage Certificates).

```bash
make build-signed                    # builds and signs, installs nothing
make install BACKUP=before-charts    # the name of the backup may be left out
```

The same two commands install the first version and every later one. Without `make`, they are `scripts/build_signed.sh` and `scripts/install.sh before-charts`.

- **Signing** lets macOS recognise the next version as the same app, so it keeps its permissions. The result of a plain `flutter build` loses them with every update.
- **Installing** does nothing while a focus session runs. Otherwise it quits the app, saves it with all its data to `~/Documents/brainrot-backup-<date>/<name>`, replaces it, starts the new version, and checks after 20 seconds that no record is missing. If the new version cannot be put in place, the old one stays. macOS may ask whether the terminal may control brainrot: that is for quitting it.

#### Going back to the version before

Quit brainrot from the menu bar, then:

```bash
# The new version has to go first: unpacking over it would mix both
cd ~/Documents/brainrot-backup-<date>/<name> &&
  rm -rf /Applications/brainrot.app &&
  ditto -x -k brainrot.app.zip /Applications
```

Only if the data is damaged as well, go back to the data of the backup. What was recorded since then is lost:

```bash
defaults import com.example.brainrot data.plist
ditto "Application Support" ~/Library/Application\ Support/com.example.brainrot
```

Then open brainrot again.

### 🎯 **First Launch Setup**
1. **Allow access**: macOS asks whether the app may control System Events. Without it, the Day view says which switches to turn on in System Settings.
2. **Use your Mac**: the strip fills by itself. Closing the window only hides it; quit from the menu bar or with Cmd+Q.
3. **Check the groups**: common apps are sorted into groups already. Change the others in the Day view or in Apps and rules.
4. **Allow notifications**, in Apps and rules, for reminders while the window is hidden.



## 🛠️ Development & Building

### 📋 **Development Requirements**
- **Flutter SDK**: 3.32 or higher
- **Dart**: 3.8.1 or higher
- **Xcode**: 14.0+ (for macOS builds)
- **macOS**: 12.0+ (for development)

### 🔧 **Development Setup**
```bash
# Clone repository
git clone https://github.com/codehand/cuddly-waffle.git
cd cuddly-waffle

# Install dependencies
flutter pub get

# Run in debug mode
flutter run -d macos

# Run tests
flutter test

# Analyze code
flutter analyze
```

### 🏗️ **Building Release Version**
```bash
# Clean previous builds
flutter clean
rm -rf build/

# Get dependencies
flutter pub get

# Build release app
flutter build macos --release

# Verify build
ls -la build/macos/Build/Products/Release/brainrot.app
```

### 📦 **Creating Distribution Package**
```bash
# Not with zip -r: it breaks the signature of the app
ditto -c -k --keepParent build/macos/Build/Products/Release/brainrot.app brainrot.app.zip
```

### 📥 **Installation from Archive**
For a Mac without the source. Quit and remove an older `brainrot.app` first.
```bash
ditto -x -k brainrot.app.zip /Applications
open /Applications/brainrot.app
```



## 📁 Project Architecture

```
lib/
├── main.dart    # Opens the window with AppShell
├── ui/          # The interface; see lib/ui/README.md
├── services/    # Recording, storage, scores, sessions, reminders, menu bar
└── models/      # What is stored, and how older versions wrote it
macos/Runner/    # Window, and the native menu bar item with its panel
test/            # Unit tests, image tests, and walks through the whole app
docs/design/     # The design of the interface
```

`lib/ui/README.md` explains how the views get their data and how to add one.

Besides Flutter and its `flutter_localizations`, the app uses six packages: `shared_preferences` for storage, `flutter_local_notifications` for notifications, `window_manager` for the window, `ffi` for the file details that Dart does not give, `slang` for the texts in four languages, and `intl` for dates and numbers. The tests also use `yaml`.

### Tests

```bash
flutter test                                         # everything
flutter test test/ui/whole_app_test.dart             # days of use in the real app widget
flutter test --update-goldens test/ui/<file>.dart    # after a wanted change of images
```

The image tests run on macOS only, because text looks different elsewhere.

To see the interface with real data, without starting the app and without changing that data:

```bash
defaults export com.example.brainrot /tmp/brainrot.plist
BRAINROT_EXPORT=/tmp/brainrot.plist BRAINROT_IMAGES=/tmp/brainrot-images \
  flutter test test/tools/export_preview_test.dart
```

This writes images of every view to the folder in `BRAINROT_IMAGES`. It refuses folders inside a git repository.



## 📖 User Guide

- **Working time** is the time in apps of the group "Làm việc". Move an app to another group and all days with records follow.
- **Away**: after five minutes without a key or mouse, time is no longer counted. Change this in Apps and rules. A locked screen counts as away at once, and a film or a call does not.
- **Health score**, 0 to 100: 40 % time at the Mac, 30 % share of work, 15 % how often you switch between apps, and 15 % keeping your limits. A part that cannot be judged is left out.
- **How long data is kept**: 30 days with every app. After that, the working time, the total and the score of each day remain.



## 🤝 Contributing

We welcome contributions! Here's how to get involved:

### 🐛 **Bug Reports**
- Use GitHub Issues to report bugs
- Include steps to reproduce
- Provide system information (macOS version, app version)

### 💡 **Feature Requests**
- Suggest new features via GitHub Issues
- Explain the use case and benefits
- Consider implementation complexity

### 🔧 **Development Contributions**
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### 📋 **Development Guidelines**
- Follow Flutter/Dart style guidelines
- Write tests for new features
- Update documentation as needed
- Ensure compatibility with macOS 12.0+



## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.



## 🙏 Acknowledgments

- **Flutter Team** - Amazing cross-platform framework
- **macOS Design Guidelines** - Inspiration for native feel
- **Digital Wellness Community** - Feedback and feature ideas
- **Open Source Contributors** - Dependencies and tools



<div align="center">

  **Made with ❤️ for digital wellness**

  [Report Bug](https://github.com/codehand/cuddly-waffle/issues) • [Request Feature](https://github.com/codehand/cuddly-waffle/issues) • [Documentation](https://github.com/codehand/cuddly-waffle/wiki)

</div>
