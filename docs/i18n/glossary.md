# Glossary

The words of the app in its four languages. Vietnamese is the source: a text
says what its Vietnamese original says, not what another translation made of
it. Use the word given here everywhere; when a better one turns up, change it
here and in every text at once.

How to add a text or a language: [lib/ui/README.md](../../lib/ui/README.md).

## Tone

All languages: short, plain, friendly. No exclamation marks, no praise beyond
what is true, no blame for being distracted. Say what happened and what it
means for the reader.

| | |
|---|---|
| Tiếng Việt | "bạn". Everyday words; `app`, `build`, `image` stay as people say them. |
| English | "you" and "your Mac". Sentence case, also on buttons and in titles. American spelling. Contractions are welcome. |
| 日本語 | です/ます in sentences, noun forms on buttons and labels (削除, not 削除します). Leave "you" out. No katakana where a common Japanese word exists. Full-width punctuation, 「」 for quotes, no space between Japanese and Latin letters. |
| Русский | «вы» in small letters. Infinitive on buttons (Удалить). ё wherever it is written in full. « » for quotes, em dash with spaces, a no-break space between a number and its unit. |

Deleting and stopping are the texts that must never be nicer than they are
clear: what goes, that it cannot be undone, and what stays.

## The interface

| Tiếng Việt | English | 日本語 | Русский | |
|---|---|---|---|---|
| Ngày, Tuần, Tháng | Day, Week, Month | 日、週、月 | День, Неделя, Месяц | The three views |
| App và quy tắc | Apps and rules | アプリとルール | Приложения и правила | |
| dải ngày | day strip, strip | 1日のタイムライン、タイムライン | лента дня, лента | The coloured band of a day |
| đoạn | block | 区間 | отрезок | One coloured piece of the strip |
| rời máy | away | 離席 | не за Mac | No key or mouse for some minutes |
| dùng máy | time on your Mac | Macの使用時間 | время за Mac | |
| Làm việc | Work | 仕事 | Работа | Group of apps |
| Xao nhãng | Distracting | 気が散るもの | Отвлекающее | Group of apps. In sentences 気が散るアプリ |
| Khác | Other | その他 | Другое | Group of apps |
| nhóm | group | グループ | группа | |
| điểm sức khoẻ | health score | 健康スコア | индекс здоровья | 0 to 100, one per day |
| giới hạn | limit | 上限 | лимит | Time per day for one app |
| nhắc nhở | reminder | リマインダー | напоминание | |
| thông báo | notification | 通知 | уведомление | What macOS shows |
| theo dõi | tracking | 記録 | запись | Noting down which app is in front |
| dữ liệu | data | データ | данные | |
| cài đặt | settings | 設定 | настройки | |
| tắt màn hình | turn off the screen | 画面をオフにする | выключить экран | Only the screen goes dark; the button does not put the Mac to sleep. Never "sleep", スリープ or «сон», which stop the Mac. macOS may still put it to sleep afterwards, when it is set to sleep after a time. On its button: Turn off screen, 画面をオフ |

## Focus

| Tiếng Việt | English | 日本語 | Русский | |
|---|---|---|---|---|
| tập trung | focus | 集中 | фокус | |
| phiên tập trung | focus session | 集中セッション | сеанс фокуса | "phiên" alone: session, セッション, сеанс |
| lần xao nhãng | distraction | 気が散った回数 | отвлечение | Opening a distracting app during a session |
| điểm (của phiên) | score | スコア | оценка | 0 to 100, of one session |
| tạm dừng, tiếp tục, kết thúc | pause, resume, end | 一時停止、再開、終了 | пауза, продолжить, завершить | |
| lên lịch | plan | 予定 | запланировать | A planned session: 予定, план |
| chuỗi tập trung | focus streak | 連続記録 | серия | |
| Làm sâu | Deep work | ディープワーク | Глубокая работа | Two hours; a kind of session |
| Pomodoro | Pomodoro | ポモドーロ | Помодоро | 25 minutes |

## Running in the background

| Tiếng Việt | English | 日本語 | Русский | |
|---|---|---|---|---|
| chạy ngầm | in the background | バックグラウンド | в фоне | |
| tiến trình | process | プロセス | процесс | |
| tiến trình phụ | helper process | 補助プロセス | вспомогательный процесс | |
| bộ nhớ | memory | メモリ | память | RAM, never the disk |
| thời gian CPU | CPU time | CPU時間 | время ЦП | As Activity Monitor says it |
| bộ xử lý | processor | プロセッサ | процессор | The chip, where "CPU" would be the time |
| nhiệt độ | temperature | 温度 | температура | Of the processor in degrees, "56 °C"; of the Mac as a whole where only macOS's level is known |
| bình thường, ấm, nóng, rất nóng | normal, warm, hot, very hot | 通常、やや高い、高い、非常に高い | нормальная, повышенная, высокая, очень высокая | The four levels macOS has for its heat. Japanese and Russian say how high the temperature is, which is how they say it of a device |
| không đo | not measured | 計測なし | нет измерений | An hour in which the app took no reading: the Mac slept or the app was closed |

## The storage tab

In Vietnamese the tab is called "Volume". The other languages say what it
shows, because "volume" would be read as loudness, and in the same tab it is
also the word for the volumes of Docker.

| Tiếng Việt | English | 日本語 | Русский | |
|---|---|---|---|---|
| Volume (the tab) | Storage | ストレージ | Хранилище | macOS uses the same words |
| đo | measure | 計測 | измерить | "Đo lại": measure again, 再計測, измерить снова |
| dọn | clear | 消去 | очистить | Files that come back by themselves. In Russian only a cache or a folder: browsers and images are «удалить» |
| xoá | delete | 削除 | удалить | Anything that does not |
| xoá hẳn | delete for good | 完全に削除 | удалить навсегда | Past the Trash |
| bộ nhớ đệm | cache | キャッシュ | кэш | |
| giải phóng | free up | 空きを増やす | освободить | |
| chỗ trống | free space | 空き容量 | свободное место | |
| máy ảo | virtual machine | 仮想マシン | виртуальная машина | |
| máy ảo Android, iOS | Android emulator, iOS simulator | Androidエミュレータ、iOSシミュレータ | эмулятор Android, симулятор iOS | As Android Studio and Xcode call them |
| phần thừa của Docker | Docker leftovers | Dockerの不要分 | лишнее в Docker | Unused images without a name and unused build cache, never named images. The button only says "clear" and the size |
| image | image | イメージ | образ | Docker |
| container | container | コンテナ | контейнер | Docker |
| volume (của Docker) | volume | ボリューム | том | Docker |
| build | build | ビルド | сборка, собрать | |
| phân tích ảnh của macOS | macOS photo analysis | macOSの写真解析 | анализ фото в macOS | `mediaanalysisd`, which macOS itself gives no name |
| bản sao dở dang | unfinished copy | 未完成のコピー | незавершённая копия | What photo analysis leaves in its cache. A finished one is a model: model, モデル, модель |
| bản cũ (của brainrot) | the old version | 古いバージョン | старая версия | Up to 1.0.0, with the old bundle id. Its dialogs are in `macos/Runner/DataMoveAtStart.swift`, because they come before Dart runs |
| bản (của Claude Code) | version | バージョン | версия | One file per version. "bản cũ": old version, 古いバージョン, старая версия |
| thư mục | folder | フォルダ | папка | |
| thư mục nhà | home folder | ホームフォルダ | домашняя папка | As macOS calls it |
| dự án (Unity) | project | プロジェクト | проект | `Library`, `Assets` and the other folders of a project keep their names |
| Chưa thêm | Not added | 追加していません | Не добавлено | A chosen folder that is not searched; the reason follows |
| Chỉ macOS dọn được | Only macOS can clear this | macOSだけが消去できます | Очистить может только macOS | The part below both groups: what the app measures but never deletes |
| macOS đang hỏi bạn | macOS is asking you | macOSが回答待ち | macOS ждёт ответа | Where a size would stand while macOS waits for its owner to say whether the app may look into a folder |

One text of this tab is not shown by the app but by macOS, under its question
whether brainrot may access data from other apps: `volume.askingReason`. It
uses the words above. macOS reads it from
`macos/Runner/<language>.lproj/InfoPlist.strings` and shows it in the
language of the Mac, whatever language the app is set to. Change it in the
YAML file and in that file at once; `test/ui/native_texts_test.dart` compares
them, and has the words it must keep.

## Never translated

`brainrot`, names of apps, files, folders of projects, images, containers and
programs, commands, paths, `macOS`, `Mac`, `Finder`, `System Events`, `Docker`,
`Gradle`, `Unity`. The tests
have the list: `untranslated` in `test/ui/support/texts.dart`.

What macOS calls its own things (System Settings, Privacy & Security, Trash
and so on) stands under `macos` in the YAML files, letter for letter as in
macOS 27, and follows the language of the Mac instead of the app's. Its own
files have the exact words:
`/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/Contents/Resources/Localizable.loctable`
for example, readable with `plutil -p`.

Two of these names are those of macOS 15.3, because macOS 27 no longer has
what they name: the page "Apple Intelligence & Siri" (`SIRI_SIDEBAR_TITLE_SAE`)
and Writing Tools, as the question before turning Apple Intelligence off
calls them (`GM_OPTOUT_WARNING_MESSAGE`), both in
`/System/Library/ExtensionKit/Extensions/SiriPreferenceExtension.appex/Contents/Resources/Localizable.loctable`.
`Apple Intelligence`, `Siri` and `Image Playground` are the same in all
four languages.

"Full Disk Access" (`fullDiskAccess`) is as Apple's own help page for
macOS 27 calls it in each language (support.apple.com, article 149699). In
Russian that is «Полный доступ к диску»; macOS 15.3 has «Доступ к диску»
there (`ALL_FILES` in the file named above), and the other three are the
same in both.

## Short forms

| | Tiếng Việt | English | 日本語 | Русский |
|---|---|---|---|---|
| 1 hour 44 minutes | 1h44 | 1h 44m | 1時間44分 | 1ч 44м |
| 1 hour 4 minutes | 1h04 | 1h 4m | 1時間4分 | 1ч 4м |
| 1 hour | 1h00 | 1h | 1時間 | 1ч |
| 42 minutes | 42p | 42m | 42分 | 42м |
| under one minute | <1p | <1m | <1分 | <1м |
| an hour on an axis | 7h | 7:00 | 7時 | 7:00 |
| in sentences | 4 giờ 35 phút | 4 hours 35 minutes | 4時間35分 | 4 ч 35 мин |

In English and Russian a space that never breaks stands inside, in sentences
between every number and its unit too. Russian abbreviates in sentences as
well: «ч» and «мин» have no cases, so the same words fit after every verb and
preposition.
