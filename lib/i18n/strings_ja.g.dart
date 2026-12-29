///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class TranslationsJa with BaseTranslations<AppLocale, Translations> implements Translations {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsJa({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.ja,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <ja>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final TranslationsJa _root = this; // ignore: unused_field

	@override 
	TranslationsJa $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsJa(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$ui$ja ui = _Translations$ui$ja._(_root);
	@override late final _Translations$format$ja format = _Translations$format$ja._(_root);
	@override late final _Translations$macos$ja macos = _Translations$macos$ja._(_root);
	@override late final _Translations$background$ja background = _Translations$background$ja._(_root);
	@override late final _Translations$focus$ja focus = _Translations$focus$ja._(_root);
	@override late final _Translations$history$ja history = _Translations$history$ja._(_root);
	@override late final _Translations$input$ja input = _Translations$input$ja._(_root);
	@override late final _Translations$menuBar$ja menuBar = _Translations$menuBar$ja._(_root);
	@override late final _Translations$rules$ja rules = _Translations$rules$ja._(_root);
	@override late final _Translations$volume$ja volume = _Translations$volume$ja._(_root);
}

// Path: ui
class _Translations$ui$ja implements Translations$ui$vi {
	_Translations$ui$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get day => '日';
	@override String get week => '週';
	@override String get month => '月';
	@override String get rules => 'アプリとルール';
	@override String get focus => '集中';
	@override String get zoomLabel => '表示';
	@override late final _Translations$ui$group$ja group = _Translations$ui$group$ja._(_root);
	@override late final _Translations$ui$focusType$ja focusType = _Translations$ui$focusType$ja._(_root);
	@override String get healthScore => '健康スコア';
	@override String get appsUsed => '使ったアプリ';
	@override String get wholeDay => '1日全体';
	@override String get pickBlock => 'タイムラインの区間をクリックすると、詳細が表示されます。';
	@override String get changeGroup => 'グループを変更';
	@override String get setLimit => '上限を設定';
	@override String get showLess => '一部のみ表示';
	@override String showMore({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '残り${count}個を表示、${time}',
	);
	@override String moreApps({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'ほか${count}個のアプリ、${time}',
	);
	@override String changeGroupOf({required Object app, required Object group}) => '${app}のグループを変更、現在は${group}';
	@override String appTooltip({required Object app, required Object time, required Object group}) => '${app}：${time}、${group}';
	@override String daySentence({required Object work, required Object total}) => '仕事は<work>${work}</work>、Macの使用は合計<total>${total}</total>です。';
	@override String daySentenceWithoutWork({required Object total}) => '仕事の時間はまだありません。Macの使用は合計<total>${total}</total>です。';
	@override String get emptyDaySentence => '今日の記録はまだありません。';
	@override String get emptyDayBody => 'Macを使うと、タイムラインが少しずつ埋まっていきます。';
	@override String get permissionSentence => 'Macの使用時間をまだ記録できません。';
	@override String get permissionTitle => 'Macの使用時間が記録されていません';
	@override String permissionReason({required Object systemSettings, required Object privacyAndSecurity}) => 'macOSの許可がないため、どのアプリを開いているかを確認できません。記録をオンにするには、「${systemSettings}」を開いて「${privacyAndSecurity}」を選び、次の操作をしてください。';
	@override String permissionStepDeviceControl({required Object deviceControl}) => '「${deviceControl}」でbrainrotをオンにします。';
	@override String permissionStepAutomation({required Object automation}) => '「${automation}」で、brainrotによるSystem Eventsの制御を許可します。';
	@override String get away => '離席';
	@override String span({required Object start, required Object end}) => '${start}〜${end}';
	@override String block({required Object group, required Object span}) => '${group}：${span}';
	@override String session({required Object type, required Object span}) => '${type}のセッション：${span}';
	@override String sessionWithScore({required Object type, required Object span, required Object score}) => '${type}のセッション：${span}、スコア${score}';
	@override String plannedSession({required Object type, required Object span}) => '予定：${type}、${span}';
	@override String stripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '1日のタイムライン、${count}区間',
	);
	@override String blockTitle({required Object group, required Object time}) => '${group}、${time}';
	@override String blockTimes({required Object span, required Object time}) => '${span}、Macの使用は${time}。';
	@override String blockSession({required Object type}) => '${type}のセッションあり。';
	@override String blockSessionWithScore({required Object type, required Object score}) => '${type}のセッションあり、スコア${score}。';
	@override String get understood => '了解';
	@override String get newAchievement => '新しい実績';
	@override String timeInApp({required Object app, required Object time}) => '${app}で${time}';
	@override String focusStreak({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '今日は集中セッションが${count}回続いています。',
	);
	@override late final _Translations$ui$achievement$ja achievement = _Translations$ui$achievement$ja._(_root);
	@override Map<String, String> get reminderMessage => {
		'subtle_time_check': 'このまま続けますか、それともここでやめますか？',
		'subtle_breath': '少し手を止めて、深呼吸しましょう。',
		'gentle_focus_reminder': '何をするためにこのアプリを開きましたか？',
		'gentle_time_awareness': 'このまま続けますか、それとも少し休みますか？',
		'mindful_intention': '続けるなら、何をやり遂げたいですか？',
		'mindful_check_in': '今の気分はどうですか？　これは役に立っていますか？',
		'reflective_purpose': '今日は何が終わったら満足できそうですか？',
		'reflective_values': 'これは本当に時間を使いたいことですか？',
	};
	@override Map<String, List<String>> get reminderSuggestions => {
		'gentle_focus_reminder': [
			'さっと見るだけ',
			'5分だけ',
			'決まった用事を1つ',
		],
		'gentle_time_awareness': [
			'あと10分',
			'少し休憩',
			'別のことに切り替え',
		],
		'mindful_intention': [
			'新しいことを学ぶ',
			'誰かと話す',
			'少し気晴らし',
			'特定の情報を探す',
		],
		'mindful_check_in': [
			'問題なし、このまま続ける',
			'そろそろ休憩',
			'もっと役に立つことに切り替え',
		],
		'reflective_purpose': [
			'自分のための作業をする',
			'友だちに電話する',
			'新しいことを学ぶ',
			'自分をいたわる',
		],
		'reflective_values': [
			'はい、大切なことです',
			'そうかも。でも気をつけたい',
			'いいえ、別のことをします',
		],
	};
}

// Path: format
class _Translations$format$ja implements Translations$format$vi {
	_Translations$format$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get underOneMinute => '1分未満';
	@override String hours({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}時間',
	);
	@override String minutes({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}分',
	);
	@override String seconds({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}秒',
	);
	@override String hoursAndMinutes({required Object hours, required Object minutes}) => '${hours}${minutes}';
	@override String minutesAndSeconds({required Object minutes, required Object seconds}) => '${minutes}${seconds}';
	@override String get shortUnderOneMinute => '<1分';
	@override String shortMinutes({required Object minutes}) => '${minutes}分';
	@override String shortHours({required Object hours}) => '${hours}時間';
	@override String shortHoursAndMinutes({required Object hours, required Object minutes}) => '${hours}時間${minutes}分';
	@override String hourOfDay({required Object hour}) => '${hour}時';
	@override String get datePattern => 'M月d日(E)';
	@override String get datePatternWithYear => 'y年M月d日(E)';
	@override String get monthPattern => 'y年M月';
	@override List<String> get shortWeekdays => [
		'月',
		'火',
		'水',
		'木',
		'金',
		'土',
		'日',
	];
	@override String get listComma => '、';
	@override String get listAnd => 'と';
	@override String get sentenceSpace => '';
	@override String gigabytes({required Object number}) => '${number} GB';
	@override String megabytes({required Object number}) => '${number} MB';
	@override String kilobytes({required Object number}) => '${number} KB';
	@override String bytes({required Object number}) => '${number} B';
	@override String celsius({required Object degrees}) => '${degrees}°C';
}

// Path: macos
class _Translations$macos$ja implements Translations$macos$vi {
	_Translations$macos$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get systemSettings => 'システム設定';
	@override String get privacyAndSecurity => 'プライバシーとセキュリティ';
	@override String get deviceControl => 'デバイスの制御とデータへのアクセス';
	@override String get automation => 'オートメーション';
	@override String get notifications => '通知';
	@override String get trash => 'ゴミ箱';
	@override String get appleIntelligenceAndSiri => 'Apple IntelligenceとSiri';
	@override String get writingTools => '作文ツール';
	@override String get fullDiskAccess => 'フルディスクアクセス';
}

// Path: background
class _Translations$background$ja implements Translations$background$vi {
	_Translations$background$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get place => 'バックグラウンド';
	@override String headline({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		zero: 'バックグラウンドで動作中の​アプリはありません。',
		other: 'バックグラウンドで​<total>${count}個のアプリ</total>が動作しています。',
	);
	@override String get reading => 'アプリの一覧を読み込んでいます。';
	@override String get unavailable => 'このMacではバックグラウンドの​アプリを読み取れません。';
	@override String get cpuMeaning => 'CPU時間とは、プロセッサが実際にそのアプリのために働いた時間です。全コアの合計なので、放置しているアプリでも何時間にもなることがあります。';
	@override String sinceWhen({required Object time}) => '今日の数値は、brainrotが計測を始めた${time}以降のものです。';
	@override String macOSLeftOut({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'macOS自体のプロセス${count}個は含まれていません。',
	);
	@override String get approximateMeaning => '≈の付いたメモリの値は概算です。';
	@override String get sortLabel => '並べ替え';
	@override late final _Translations$background$sort$ja sort = _Translations$background$sort$ja._(_root);
	@override String get columnApp => 'アプリ';
	@override String get columnBackground => 'バックグラウンド';
	@override String get columnCpu => '今日のCPU';
	@override String get columnMemory => 'メモリ';
	@override String get notOpenedToday => '今日は未使用';
	@override String get onlyHelpers => '補助プロセスのみ';
	@override String get runsAsSystem => 'システム権限';
	@override String get toolsRow => 'その他のツールとサービス';
	@override String processCount({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}プロセス',
	);
	@override String factBackground({required Object time}) => '今日はバックグラウンドで${time}';
	@override String factCpu({required Object time}) => 'CPU ${time}';
	@override String factMemory({required Object memory}) => 'メモリ${memory}';
	@override String dayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'バックグラウンドで${count}個、${app} ${memory}',
	);
	@override String pastDayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'この日はバックグラウンドで${count}個、${app} ${memory}',
	);
	@override String get openPlace => 'バックグラウンドのアプリとストレージ';
	@override String get processor => 'プロセッサ';
	@override String hottestToday({required Object temperature, required Object time}) => '今日の最高は${temperature}（${time}）';
	@override String get temperature => '温度';
	@override late final _Translations$background$heat$ja heat = _Translations$background$heat$ja._(_root);
	@override String highestLevelToday({required Object level, required Object time}) => '今日の最高は「${level}」（${time}）';
	@override String get temperatureStrip => '今日のプロセッサ温度';
	@override String get levelStrip => '今日のMacの温度';
	@override String hourValue({required Object hour, required Object value}) => '${hour}、${value}';
	@override String hourRange({required Object hour, required Object low, required Object high}) => '${hour}、${low}〜${high}';
	@override String hourNotMeasured({required Object hour}) => '${hour}、計測なし';
	@override String stripStep({required Object span, required Object value}) => '${span}、${value}';
}

// Path: focus
class _Translations$focus$ja implements Translations$focus$vi {
	_Translations$focus$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get chooserEyebrow => '集中';
	@override String get chooserHeadline => '集中セッションを始めましょう。';
	@override String get sessionKindLabel => 'セッションの種類';
	@override String get freeLength => '自由に設定';
	@override String get lengthLabel => '長さ';
	@override String get shorter => '5分短く';
	@override String get longer => '5分長く';
	@override String get distractingAppsTitle => '気が散るアプリ';
	@override String get modeChosen => '選んだアプリ';
	@override String get modeAllOthers => 'それ以外すべて';
	@override String get modeChosenHint => '選んだアプリを、気が散るアプリとして数えます。';
	@override String get modeAllOthersHint => '選んだアプリ以外をすべて、気が散るアプリとして数えます。';
	@override String get noBlocking => 'アプリはブロックされません。気が散るアプリを開くと、スコアが下がるだけです。';
	@override String get noAppsChosen => 'アプリが選ばれていないため、セッションにスコアは付きません。';
	@override String get noAppsToOffer => '選べるアプリの記録がまだありません。';
	@override String get start => '開始';
	@override String get planForLater => '予定を追加…';
	@override String kindWithLength({required Object type, required Object length}) => '${type} · ${length}';
	@override String startLabel({required Object type, required Object length}) => '${type}を開始、${length}';
	@override String sessionStripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '集中セッションのタイムライン、気が散った回数は${count}回',
	);
	@override String appCounts({required Object app}) => '${app}、気が散るアプリに含まれています';
	@override String appDoesNotCount({required Object app}) => '${app}、気が散るアプリに含まれていません';
	@override String runningEyebrow({required Object type, required Object length}) => '${type}、${length}';
	@override String get remaining => '残り時間です。';
	@override String remainingInApp({required Object app}) => '残り時間です。現在のアプリは<app>${app}</app>です。';
	@override String get pausedNow => '一時停止中です。';
	@override String get pause => '一時停止';
	@override String get resume => '再開';
	@override String get end => '終了';
	@override String get noDistractionsYet => 'まだ一度も気が散っていません。';
	@override String get notTracked => 'このセッションでは、気が散った回数を記録していません。';
	@override String distractionLine({required num n, required Object count, required Object time, required Object apps}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '気が散った回数は${count}回、合計${time}：${apps}',
	);
	@override String countsAsDistraction({required Object apps}) => '気が散るアプリ：${apps}';
	@override String allExceptAllowed({required Object apps}) => '気が散るアプリ：${apps}以外のすべて';
	@override String pausedFor({required Object time}) => '一時停止の時間：${time}';
	@override String machineSlept({required Object time}) => 'Macが${time}スリープしていました。この時間は含まれません。';
	@override String minuteAxis({required Object minutes}) => '${minutes}分';
	@override String remainingLabel({required Object time}) => '残り${time}';
	@override String headerRunning({required Object clock}) => '集中 · ${clock}';
	@override String get headerPaused => '一時停止中';
	@override String headerRunningLabel({required Object time}) => '集中セッション中、残り${time}。セッションを開く。';
	@override String get resultEyebrow => 'セッション終了';
	@override String resultHeadline({required Object time}) => '<work>${time}</work>集中しました。';
	@override String resultScore({required Object score}) => 'スコア：${score}';
	@override String get resultNoScore => 'スコアなし：気が散った回数を記録していませんでした。';
	@override String get resultNoDistractions => '一度も気が散りませんでした。';
	@override String get endedEarly => '目標の時間より前に、セッションを終えました。';
	@override String endedBySleep({required Object time}) => 'Macのスリープが長すぎたため、セッションは${time}に終了しました。';
	@override String reachedTarget({required Object length}) => '目標の${length}を達成しました。';
	@override String get backToDay => '日表示に戻る';
	@override String get newSession => '新しいセッション';
	@override String finishedTitle({required Object type}) => '${type}のセッションが終了';
	@override String finishedBody({required Object time}) => '${time}集中しました。';
	@override String finishedBodyWithScore({required Object time, required Object score}) => '${time}集中しました。スコアは${score}です。';
	@override String stoppedTitle({required Object type}) => '${type}のセッションが途中で終了';
	@override String upcomingToday({required Object type, required Object time, required Object length}) => '予定：<type>${type}</type>、${time}から${length}';
	@override String upcomingTomorrow({required Object type, required Object time, required Object length}) => '予定：<type>${type}</type>、明日${time}から${length}';
	@override String get today => '今日';
	@override String get tomorrow => '明日';
	@override String get edit => '編集';
	@override String get delete => '削除';
	@override String get save => '保存';
	@override String get cancel => 'キャンセル';
	@override String get planTitle => '集中セッションの予定';
	@override String get planTimeLabel => '開始時刻';
	@override String get earlier15 => '15分早く';
	@override String get later15 => '15分遅く';
	@override String get timeFieldLabel => '開始時刻、例：16:00';
	@override String get timeInvalid => '時刻が正しくありません。';
	@override String get timeInPast => 'この時刻は過ぎています。';
	@override String get planSaved => '予定を追加しました。';
	@override String planToday({required Object type, required Object time, required Object length}) => '${type}、${time}から${length}';
	@override String planTomorrow({required Object type, required Object time, required Object length}) => '${type}、明日${time}から${length}';
	@override String editOf({required Object plan}) => '編集：${plan}';
	@override String deleteOf({required Object plan}) => '削除：${plan}';
	@override String planDueTitle({required Object type}) => '${type}の時間です';
	@override String get planDueBody => '開始するには「集中」を開いてください。そのままにすると、この予定は自動的に消えます。';
	@override String planDueBanner({required Object type, required Object time}) => '${type}の時間です（${time}）。';
	@override String startPlanned({required Object type}) => '${type}を開始';
	@override String get skipPlanned => 'スキップ';
}

// Path: history
class _Translations$history$ja implements Translations$history$vi {
	_Translations$history$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get previousDay => '前の日';
	@override String get nextDay => '次の日';
	@override String get today => '今日';
	@override String get previousMonth => '前の月';
	@override String get nextMonth => '次の月';
	@override String get thisMonth => '今月';
	@override late final _Translations$history$yesterday$ja yesterday = _Translations$history$yesterday$ja._(_root);
	@override late final _Translations$history$thatDay$ja thatDay = _Translations$history$thatDay$ja._(_root);
	@override String get onlyScoreLeft => 'この日の記録は、健康スコアだけが残っています。';
	@override String get nothingKnown => 'この日のデータはありません。';
	@override String get storedTitle => '残っている記録';
	@override String storedReason({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'アプリごとの詳細は${count}日間保存されます。その後は、合計と健康スコアだけが残ります。',
	);
	@override String get workUnknown => 'この日の仕事の時間はわかりません。';
	@override String get screenTime => 'Macの使用';
	@override String get lastSevenDays => '過去7日間';
	@override String get workColumn => '仕事';
	@override String get scoreColumn => 'スコア';
	@override String get noDetails => '合計のみ';
	@override String get averageScore => '平均スコア';
	@override String weekRow({required Object day, required Object weekday}) => '${day}日(${weekday})';
	@override String weekPeak({required Object start, required Object end, required Object share}) => '仕事が最も多いのは<work>${start}時〜${end}時</work>で、1週間の仕事の${share}%を占めます。';
	@override String weekWork({required Object work}) => '仕事の時間は<work>${work}</work>です。';
	@override String get weekNoWork => '仕事の時間はまだありません。';
	@override String get weekEmpty => '記録はまだありません。';
	@override String monthWork({required num n, required Object count, required Object work}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'データのある${count}日間で、仕事は<work>${work}</work>です。',
	);
	@override String monthWorkOfSomeDays({required num n, required Object count, required Object work}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}日間で、仕事は<work>${work}</work>です。',
	);
	@override String monthAverageScore({required Object score}) => '健康スコアの平均は<total>${score}</total>です。';
	@override String get thisMonthEmpty => '今月の記録はまだありません。';
	@override String get monthEmpty => 'この月のデータはありません。';
	@override String score({required Object score}) => 'スコア${score}';
	@override String olderDays({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'タイムラインは${count}日間保存され、その後は仕事の時間と健康スコアだけが残ります。',
	);
	@override String daysWithoutWorkTime({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '仕事の時間がわからない日が${count}日あります。',
	);
	@override String get factNoWork => '仕事の時間なし';
	@override String factWork({required Object time}) => '仕事${time}';
	@override String factTotal({required Object time}) => 'Macの使用${time}';
	@override String factScore({required Object score}) => '健康スコア${score}';
	@override String get factNothing => 'データなし';
}

// Path: input
class _Translations$input$ja implements Translations$input$vi {
	_Translations$input$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String opens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}回使用',
	);
	@override String keyPresses({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'キー${count}回',
	);
	@override String mouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'クリック${count}回',
	);
	@override String typingTime({required Object time}) => '入力${time}';
	@override String mouseTime({required Object time}) => 'マウス${time}';
	@override String get noData => 'キーとマウスのデータなし';
	@override String appOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'アプリを${count}回使用',
	);
	@override String dayTimes({required Object typing, required Object mouse}) => '入力${typing} · マウス${mouse}';
	@override String shortOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}回使用',
	);
	@override String shortMouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'クリック${count}回',
	);
	@override String shortTypingTime({required Object time}) => '入力${time}';
	@override String shortMouseTime({required Object time}) => 'マウス${time}';
	@override String asSentence({required Object facts}) => '${facts}';
	@override String get privacyLabel => 'キーとマウス';
	@override String get privacyValue => '回数のみ';
	@override String get privacyMeaning => 'キーを押した回数とクリックの回数だけを数えます。どのキーを押したかは決して記録しません。';
}

// Path: menuBar
class _Translations$menuBar$ja implements Translations$menuBar$vi {
	_Translations$menuBar$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get open => 'brainrotを開く';
	@override String get quit => 'brainrotを終了';
	@override String get start25 => '25分間集中';
	@override String get openApp => 'アプリを開く';
	@override String working({required Object time}) => '仕事：${time}';
	@override String get nothingYet => '仕事の時間はまだありません';
	@override String get pause => '一時停止';
	@override String get resume => '再開';
	@override String get end => '終了';
	@override String remaining({required Object clock}) => '残り${clock}';
	@override String pausedRemaining({required Object clock}) => '一時停止中、残り${clock}';
	@override String itemLabel({required Object time}) => 'brainrot、仕事${time}';
	@override String runningItemLabel({required Object type, required Object remaining}) => '${type}、${remaining}';
	@override String get stripLabelEmpty => '今日のタイムライン、データはまだありません';
	@override String stripLabel({required Object work, required Object total}) => '今日のタイムライン：仕事${work}、Macの使用${total}';
	@override String get screenOff => '画面をオフ';
	@override String screenOffIn({required Object time}) => '${time}後に画面がオフになります。クリックするとキャンセルします。';
	@override String get screenOffFailed => '画面をオフにできませんでした。macOSがコマンドを実行しませんでした。';
	@override String limitNearTitle({required Object app}) => '${app}の上限まであと少し';
	@override String limitNearBody({required Object time}) => '今日の上限まで、残り${time}です。';
	@override String limitOverTitle({required Object app}) => '${app}の上限に達しました';
	@override String get limitReachedBody => '今日の分を使い切りました。';
	@override String limitOverBody({required Object time}) => '今日の上限を${time}超えています。';
	@override String get notificationsOffTitle => '通知がオフです';
	@override String notificationsOffBody({required Object systemSettings, required Object notifications}) => 'ウインドウを隠しているときもリマインダーを受け取るには、「${systemSettings}」›「${notifications}」› brainrotでオンにしてください。';
}

// Path: rules
class _Translations$rules$ja implements Translations$rules$vi {
	_Translations$rules$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get title => 'アプリごとに1行。設定はすべてここで。';
	@override String get searchHint => 'アプリを検索';
	@override String get columnApp => 'アプリ';
	@override String get columnGroup => 'グループ';
	@override String get columnLimit => '1日の上限';
	@override String get columnReminder => 'リマインダー';
	@override String get columnToday => '今日';
	@override String get none => 'なし';
	@override String get emptyTable => '記録されたアプリはまだありません。Macを使うと、表が少しずつ埋まっていきます。';
	@override String get noMatches => '一致するアプリはありません。';
	@override String showMoreApps({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '残り${count}個のアプリを表示',
	);
	@override String groupOf({required Object app}) => '${app}のグループ';
	@override String limitOf({required Object app}) => '${app}の1日の上限';
	@override String reminderOf({required Object app}) => '${app}のリマインダー';
	@override String cellLabel({required Object what, required Object value}) => '${what}：${value}';
	@override String todayOf({required Object app, required Object time}) => '${app}、今日：${time}';
	@override String get workHoursOnly => '勤務時間中のみ';
	@override String get workHoursMeaning => '月曜日から金曜日の9時〜17時にお知らせします。';
	@override String reminderAfter({required Object time}) => '${time}後';
	@override String reminderInWorkHours({required Object time}) => '${time}後 · 勤務時間中';
	@override String get tracking => '記録';
	@override String get trackingOn => 'オン';
	@override String get trackingOff => '一時停止';
	@override String get idleLabel => '離席とみなすまでの時間';
	@override String get keepLabel => 'データの保存期間';
	@override String keepValue({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}日間',
	);
	@override String get keepMeaning => 'それより古い詳細は自動的に削除されます。合計と健康スコアは残ります。';
	@override String get language => '言語';
	@override String get languageOfMac => 'Macに合わせる';
	@override String get notifications => '通知';
	@override String get notificationsOn => 'オン';
	@override String get notificationsOff => 'オフ';
	@override String get notificationsNotAsked => '未設定';
	@override String get notificationsMeaning => 'ウインドウを隠しているときのリマインダーに必要です。';
	@override String get allowNotifications => '通知をオンにする';
	@override String openSystemSettings({required Object systemSettings}) => '「${systemSettings}」を開く';
	@override String get deleteAll => 'すべてのデータを削除';
	@override String get deleteTitle => 'すべてのデータを削除しますか？';
	@override String get deleteWhat => '記録したものをすべて削除します：Macの使用時間、キーとクリックの回数、バックグラウンドのアプリの数値、毎日の健康スコア、集中セッションとその予定、集中の連続記録、使用パターン、リマインダーの履歴、上限の警告の履歴。この操作は取り消せません。';
	@override String get deleteKept => '自分で決めたもの（アプリのグループ、上限、リマインダー、設定）は残ります。';
	@override String get deleteOldVersion => '古いバージョンのbrainrotのデータがこのMacに残っています。一緒には削除されません。削除するには、Finderで次のものを削除してください：';
	@override String get delete => '削除';
	@override String get cancel => 'キャンセル';
}

// Path: volume
class _Translations$volume$ja implements Translations$volume$vi {
	_Translations$volume$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get tab => 'ストレージ';
	@override String get tabsLabel => 'このページの項目';
	@override String headline({required Object size}) => '約<total>${size}</total>を消去できます。';
	@override String get firstMeasuring => '消去できる容量を計測しています。';
	@override String get unavailable => 'このMacでは容量を計測できません。';
	@override String get approximateMeaning => '数値は概算です。ハードリンクやAPFSのクローンで共有されているファイルは、削除しても空きがその分だけ増えるとは限りません。';
	@override String measuredWhen({required Object time}) => '${time}に計測。';
	@override String get measuringNow => '計測中…';
	@override String get remeasure => '再計測';
	@override String diskUsed({required Object size}) => '使用済み${size}';
	@override String diskClearable({required Object size}) => 'うち消去可能${size}';
	@override String diskFree({required Object size}) => '空き${size}';
	@override String diskBarLabel({required Object used, required Object clearable, required Object free}) => 'ディスク：${used}、${clearable}、${free}';
	@override late final _Translations$volume$groupTitle$ja groupTitle = _Translations$volume$groupTitle$ja._(_root);
	@override late final _Translations$volume$groupMeaning$ja groupMeaning = _Translations$volume$groupMeaning$ja._(_root);
	@override String get emptyGroup => '大きなものはありません。';
	@override String showMore({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '残り${count}項目を表示、${size}',
	);
	@override String get showLess => '一部のみ表示';
	@override String get clearButton => '消去';
	@override String get openInFinder => 'Finderで開く';
	@override String clearButtonLabel({required Object name}) => '${name}を消去';
	@override String clearQuestion({required Object name}) => '${name}を消去しますか？';
	@override String openInFinderLabel({required Object name}) => '${name}をFinderで開く';
	@override String rowLabel({required Object name, required Object size}) => '${name}、${size}';
	@override String get unreadable => 'macOSが読み取りを拒否';
	@override String unreadableMeaning({required Object button, required Object systemSettings, required Object privacyAndSecurity, required Object fullDiskAccess}) => 'このフォルダは別のプログラムのものなので、macOSがbrainrotによる読み取りを許可していません。そのため、どれだけあるか分かりません。macOSに尋ねられたときに許可しなかった場合、その答えはbrainrotを終了するまで有効です。もう一度尋ねてもらうには、brainrotを終了して開き直し、「${button}」を押してください。「${systemSettings}」でこのフォルダを開けるのは「${privacyAndSecurity}」›「${fullDiskAccess}」だけですが、それはこのフォルダよりはるかに多くのものを開きます。brainrotには必要ありません。';
	@override String get asking => 'macOSが回答待ち';
	@override String get askingMeaning => 'このフォルダは別のプログラムのものなので、brainrotにほかのアプリのデータへのアクセスを許可するか、macOSが尋ねています。その質問はほかのウインドウの後ろに隠れていることがあるので、探してください。答えるまで、どれだけあるか分かりません。';
	@override String get askingReason => 'brainrotは、macOSの写真解析のキャッシュに残された未完成のコピーを計測し、指示があったときにだけ消去するために、キャッシュの中身を見ます。コピーに写真や書類は含まれていません。';
	@override Map<String, String> get entryName => {
		'go-build': 'Goのビルドキャッシュ',
		'go-mod': '取得済みのGoモジュール',
		'gradle': 'Gradleのキャッシュ',
		'npm-cache': 'npmのキャッシュ',
		'npx': 'npxで実行したパッケージ',
		'uv': 'uvのキャッシュ',
		'bun': 'Bunのキャッシュ',
		'updaters': 'アップデートの残りファイル',
		'homebrew': 'Homebrewのキャッシュ',
		'goimports': 'goimportsのキャッシュ',
		'electron': 'Electronのキャッシュ',
		'electron-builder': 'electron-builderのキャッシュ',
		'pip': 'pipのキャッシュ',
		'pnpm': 'pnpmのキャッシュ',
		'xcode-derived': 'Xcodeのビルドキャッシュ',
		'claude-vm': 'Claudeアプリの仮想マシン',
		'android-avd': 'Androidエミュレータ',
		'codex-runtimes': 'Codexのランタイム',
		'codebase-memory': 'codebase-memoryの索引',
		'playwright': 'Playwrightのブラウザ',
		'photo-analysis': 'macOSの写真解析が残した未完成のコピー',
		'simulators': 'XcodeのiOSシミュレータ',
		'docker': 'Docker',
		'chrome': 'Chromeのキャッシュ',
		'puppeteer': 'Puppeteerのブラウザ',
		'camoufox': 'Camoufoxのブラウザ',
		'camoucat': 'Camoucatのブラウザ',
		'claude-code': 'Claude Codeの古いバージョン',
		'unity-library': 'UnityプロジェクトのLibraryフォルダ',
		'tmp': '/private/tmpの大きなフォルダ',
		'apple-intelligence': 'Apple Intelligenceのモデル',
	};
	@override Map<String, String> get entryObject => {
		'go-build': 'Goのビルドキャッシュ',
		'go-mod': '取得済みのGoモジュール',
		'gradle': 'Gradleのキャッシュ',
		'npm-cache': 'npmのキャッシュ',
		'npx': 'npxで実行したパッケージ',
		'uv': 'uvのキャッシュ',
		'bun': 'Bunのキャッシュ',
		'updaters': 'アップデートの残りファイル',
		'homebrew': 'Homebrewのキャッシュ',
		'goimports': 'goimportsのキャッシュ',
		'electron': 'Electronのキャッシュ',
		'electron-builder': 'electron-builderのキャッシュ',
		'pip': 'pipのキャッシュ',
		'pnpm': 'pnpmのキャッシュ',
		'xcode-derived': 'Xcodeのビルドキャッシュ',
		'claude-vm': 'Claudeアプリの仮想マシン',
		'android-avd': 'Androidエミュレータ',
		'codex-runtimes': 'Codexのランタイム',
		'codebase-memory': 'codebase-memoryの索引',
		'playwright': 'Playwrightのブラウザ',
		'photo-analysis': 'macOSの写真解析が残した未完成のコピー',
		'simulators': 'XcodeのiOSシミュレータ',
		'docker': 'Docker',
		'chrome': 'Chromeのキャッシュ',
		'puppeteer': 'Puppeteerのブラウザ',
		'camoufox': 'Camoufoxのブラウザ',
		'camoucat': 'Camoucatのブラウザ',
		'claude-code': 'Claude Codeの古いバージョン',
		'unity-library': 'UnityプロジェクトのLibrary',
		'tmp': '/private/tmpの大きなフォルダ',
		'apple-intelligence': 'Apple Intelligenceのモデル',
	};
	@override Map<String, String> get consequence => {
		'go-build': 'Goは最初からビルドし直します。次のビルドは時間がかかります。',
		'go-mod': 'Goは必要に応じてモジュールを再ダウンロードします。非公開のモジュールにはアクセス権が必要です。',
		'gradle': 'Gradleは必要に応じて再ダウンロードし、ビルドし直します。',
		'npm-cache': 'npmは必要に応じてパッケージを再ダウンロードします。',
		'npx': '次に実行するとき、npxがパッケージを再ダウンロードします。消去するのは、動作中のプロセスが使っていないパッケージだけです。',
		'uv': 'uvは必要に応じてパッケージを再ダウンロードします。',
		'bun': 'Bunは必要に応じてパッケージを再ダウンロードします。',
		'updaters': 'アップデート待ちのアプリは、アップデートを再ダウンロードします。',
		'homebrew': 'Homebrewは必要に応じて再ダウンロードします。',
		'goimports': 'goimportsは実行時にキャッシュを作り直します。',
		'electron': 'アプリをビルドするとき、Electronを再ダウンロードします。',
		'electron-builder': 'アプリをパッケージ化するとき、electron-builderが再ダウンロードします。',
		'pip': 'pipは必要に応じてパッケージを再ダウンロードします。',
		'pnpm': 'pnpmは必要に応じてパッケージを再ダウンロードします。',
		'xcode-derived': 'Xcodeは最初からビルドし直します。',
		'claude-vm': 'Claudeアプリが使っている仮想マシンです。削除すると、アプリは最初からダウンロードし直すことになります。容量はClaudeアプリの中で減らしてください。',
		'android-avd': 'Androidエミュレータと、その中のデータです。使わないものは、Android StudioのDevice Managerで削除してください。',
		'codex-runtimes': 'ツールがダウンロードしたランタイムです。必要になれば再ダウンロードされます。',
		'codebase-memory': 'codebase-memoryが作成した、ソースコードの索引です。削除すると、最初から索引を作り直すことになります。',
		'playwright': '削除しても安全ですが、次にテストを実行する前に、「npx playwright install」でブラウザを再ダウンロードする必要があります。削除するのはPlaywrightがダウンロードしたブラウザとツールだけです。Playwright MCPのブラウザプロファイル（ログイン情報を含みます）など、このフォルダ内のほかのものはそのまま残ります。',
		'photo-analysis': '削除するのは、macOSの写真解析が作りかけのまま残したモデルのコピーだけです。写真や書類は含まれていません。完成したモデルはそのまま残り、使用中のコピーや書き込まれたばかりのコピーも残します。',
		'simulators': 'iOSシミュレータと、その中のデータです。使わないものはXcodeで削除してください。「xcrun simctl delete unavailable」で削除されるのは、このXcodeが対応しなくなったものだけです。',
		'docker': '削除したイメージは、必要になったら再びビルドするかプルする必要があります。',
		'chrome': 'Chromeは必要に応じてページや画像を再ダウンロードします。最初のうちはページの表示が少し遅くなります。ブックマーク、履歴、パスワードはここにはありません。消去する前にChromeを終了してください。',
		'puppeteer': '削除しても安全ですが、次に実行する前に、「npx puppeteer browsers install」でブラウザを再ダウンロードする必要があります。',
		'camoufox': '削除しても安全ですが、次に実行する前に、ブラウザを再ダウンロードする必要があります。Pythonのパッケージを使っている場合は「python3 -m camoufox fetch」、npmのパッケージcamoufox-jsを使っている場合は「npx camoufox-js fetch」を実行してください。Camoufoxは現在Camoucatという名前になっています。新しいcamoucatパッケージも、専用のフォルダがまだない間はこのフォルダを使い続けます。その場合のコマンドは「python3 -m camoucat fetch」または「npx camoucat fetch」です。',
		'camoucat': '削除しても安全ですが、次に実行する前に、ブラウザを再ダウンロードする必要があります。Pythonのパッケージを使っている場合は「python3 -m camoucat fetch」、npmのパッケージを使っている場合は「npx camoucat fetch」を実行してください。',
		'claude-code': '削除するのは、使われなくなったClaude Codeのバージョンだけです。claudeコマンドが起動するバージョンはそのまま残り、実行中のバージョンや書き込まれたばかりのバージョンも残します。古いバージョンはClaude Codeには不要ですが、戻したい場合は再インストールが必要です。',
		'unity-library': '次にプロジェクトを開くと、UnityがLibraryフォルダを作り直します。すべてをもう一度読み込んでコンパイルするため、そのときは開くのに時間がかかります。削除するのはLibraryの中身だけで、Assets、Packages、ProjectSettings、UserSettings、Buildなど、プロジェクトのほかのものはそのまま残ります。',
		'tmp': 'プログラムやスクリプトが/private/tmpに残したフォルダです。スクリプトがまだ必要としているか分からないため、このアプリでは削除しません。Finderで確認して、不要だと分かっているものを自分で削除してください。3日以上読み書きされていないファイルは、macOSも自動的に削除します。',
		'apple-intelligence': 'これらのモデルは、空き容量が必要になったときにmacOSが自動的に削除します。そのため、オフにしたあともしばらくこの数字が変わらないことがあります。',
	};
	@override String get dockerPlace => 'OrbStackの仮想マシン内';
	@override String dockerSummary({required Object images, required Object cache}) => '未使用のイメージ${images} · ビルドキャッシュ${cache}';
	@override String dockerVolumes({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '現在どのコンテナにも使われていないボリュームが${count}個あり、${size}を占めています。プロジェクトのデータベースなど、実際のデータかもしれないため、このアプリはボリュームを削除しません。OrbStackかdockerコマンドでのみ削除できます。',
	);
	@override String dockerPruneButton({required Object size}) => '${size}を消去';
	@override String dockerPruneButtonLabel({required Object size}) => 'Dockerの不要分${size}を消去';
	@override String get dockerPruneLabel => 'Dockerの不要分を消去';
	@override String get dockerPruneQuestion => 'Dockerの不要分を消去しますか？';
	@override late final _Translations$volume$dockerPruneMeaning$ja dockerPruneMeaning = _Translations$volume$dockerPruneMeaning$ja._(_root);
	@override late final _Translations$volume$dockerConfirmBody$ja dockerConfirmBody = _Translations$volume$dockerConfirmBody$ja._(_root);
	@override String get images => '名前はあるがどのコンテナも使っていないイメージ';
	@override String get deleteImage => '削除';
	@override String deleteImageLabel({required Object image}) => 'イメージ${image}を削除';
	@override String get imageWithoutTag => 'タグなし';
	@override String imageOtherNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'ほか${count}個の名前',
	);
	@override String get createdUnknown => '作成日不明';
	@override String get createdToday => '今日作成';
	@override String get createdYesterday => '昨日作成';
	@override String createdDaysAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}日前に作成',
	);
	@override String createdMonthsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}か月前に作成',
	);
	@override String createdYearsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}年以上前に作成',
	);
	@override String moreImages({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '残り${count}個のイメージを表示、${size}',
	);
	@override String smallImages({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'ほかに${count}個のイメージがありますが、一覧には表示していません。データをほかのイメージと共有しているか、もともと小さいため、1つずつ削除しても空きはほとんど増えません。',
	);
	@override String get imageDialogTitle => 'イメージの削除';
	@override String get imageDialogQuestion => 'このイメージを削除しますか？';
	@override String imageHasNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'これらは同じイメージの${count}個の名前で、イメージと一緒になくなります。',
	);
	@override String imageConfirmBody({required Object size}) => 'このイメージだけが使っている約${size}を完全に削除します。この操作は取り消せません。必要になったら、再びプルしてください。このMacでビルドし、まだどこにもプッシュしていないイメージは、ビルドし直す必要があります。';
	@override String get imageChecking => 'このイメージを使っているコンテナがないか確認しています…';
	@override String get imageDeleting => 'イメージを削除しています…';
	@override String imageInUse({required num n, required Object containers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '削除していません。このイメージはコンテナ${containers}が使っています。',
	);
	@override String get imageChanged => '確認したときからイメージが変わっているため、削除を中止しました。一覧を読み込み直しました。';
	@override String get imageRefused => 'Dockerがこのイメージの削除を拒否しました。ほかのイメージかコンテナが必要としている可能性があります。';
	@override String get imageSilent => 'Dockerが応答しないため、何も削除していません。後でもう一度お試しください。';
	@override String get imageFailed => '削除中にDockerが応答しなくなったか、エラーになりました。イメージが残っているかどうかはわかりません。一覧を読み込み直しました。';
	@override String imageNamesGone({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: 'なお、イメージの名前${names}はすでに削除されています。',
	);
	@override String get imageDeletedUnknownSize => 'イメージを削除しました。空きがどれだけ増えたかは、Dockerから報告がありません。';
	@override String get imageDeletedNothingFreed => 'イメージを削除しましたが、空きはほとんど増えていません。データをほかのイメージがまだ使っています。';
	@override String imageDeleted({required Object size}) => 'イメージを削除しました。Dockerによると、空きが約${size}増えました。';
	@override String get dockerClearing => 'Dockerの不要分を消去しています…';
	@override String dockerFreed({required Object size}) => 'Dockerによると、空きが約${size}増えました。';
	@override String get dockerFailed => '消去中にDockerが応答しなくなったため、どれだけ消去できたかわかりません。OrbStackで確認してから、再計測してください。';
	@override String confirmBody({required Object place, required Object size, required Object trash}) => '${place}の約${size}を完全に削除します。「${trash}」には入らず、この操作は取り消せません。';
	@override String get cancel => 'キャンセル';
	@override String get confirmClear => '完全に削除';
	@override String get checking => '使用中のものがないか確認しています…';
	@override String inUse({required num n, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '消去していません。${programs}がここを使っています。終了してから、もう一度お試しください。',
	);
	@override String unnamedProgram({required Object pid}) => 'プロセス${pid}';
	@override String get gradleIdle => 'Gradleがバックグラウンドで動作し、ここを使っていますが、ビルドはしていません。次のビルドのとき、Gradleは自動的に起動します。';
	@override String get later => '後で';
	@override String get stopGradle => '停止してキャッシュを消去';
	@override String get gradleBuilding => 'Gradleがビルド中のため、消去していません。ビルドが終わってから、もう一度お試しください。';
	@override String get gradleStopping => 'Gradleを停止しています…';
	@override String gradleStays({required num n, required Object helpers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '停止を求めましたが、${helpers}がまだ動作しているため、何も消去していません。数分後にもう一度お試しください。',
	);
	@override String get checkFailed => 'ここを使っているアプリがあるか確認できなかったため、何も消去していません。';
	@override String get unsafePath => 'フォルダが想定と違うため、何も消去していません。';
	@override String get unreadableNow => 'macOSがこのフォルダの読み取りを許可していないため、何も消去していません。';
	@override Map<String, String> get holdsData => {
		'camoufox': 'このフォルダには、Camoucat Proが保存したブラウザセッション（pro/profiles内）が残っている可能性があり、それらは再ダウンロードできないため、何も消去していません。',
	};
	@override String get askingNow => 'brainrotにこのフォルダの読み取りを許可するか、macOSが尋ねています。その質問はほかのウインドウの後ろに隠れていることがあります。答えると、確認を続けます。';
	@override String get copiesBusy => '消去していません。これらのコピーは使用中か、書き込まれたばかりです。数分後にもう一度お試しください。';
	@override String clearing({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '消去中… ${count}項目、${size}を削除しました。',
	);
	@override String get stop => '停止';
	@override String get close => '閉じる';
	@override String freed({required Object size}) => '${size}空きました（空き容量の増加分で計測）。';
	@override String clearedWithoutDf({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '消去が終わりました。${count}項目、${size}を削除しました。空き容量の増加分は、今回は計測できませんでした。',
	);
	@override String stoppedAfter({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}項目、${size}を削除したところで停止しました。残りはそのままです。',
	);
	@override String get stoppedBeforeAny => '停止しました。何も削除していません。';
	@override String leftBehind({required num n, required Object count, required Object reasons}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${count}項目を削除できませんでした：${reasons}。',
	);
	@override late final _Translations$volume$leftReason$ja leftReason = _Translations$volume$leftReason$ja._(_root);
	@override String skippedInUse({required num n, required Object programs, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '${programs}が使っているため、${count}個のパッケージを残しました。',
	);
	@override String copiesKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '使用中か書き込まれたばかりのコピーを${count}個残しました。',
	);
	@override String get versionsBusy => '消去していません。これらの古いバージョンは実行中か、書き込まれたばかりです。使っているClaude Codeのセッションを終了してから、もう一度お試しください。';
	@override String versionsKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '実行中か書き込まれたばかりのバージョンを${count}個残しました。',
	);
	@override String get currentUnknown => 'claudeコマンドがどのバージョンを起動するのか確認できなかったため、何も消去していません。';
	@override String largeFolders({required Object size}) => '${size}以上のフォルダ';
	@override String moreFolders({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '残り${count}個のフォルダを表示、${size}',
	);
	@override String appleIntelligenceAdvice({required Object systemSettings, required Object pane, required Object writingTools}) => 'Apple Intelligenceを使っていない場合は、「${systemSettings}」›「${pane}」でオフにできます。オフにすると、「${writingTools}」やImage Playgroundなど、Apple Intelligenceが必要な機能は使えなくなります。';
	@override String get appleIntelligenceUnmeasured => 'macOSがbrainrotにこれらのフォルダの中身を見せないため、Apple Intelligenceのモデルがどれだけの容量を使っているか分かりません。Apple Intelligenceがオンの間は通常数GBを使いますが、オフにすると、空き容量が必要になったときにmacOSが自動的に削除します。';
	@override String get appleIntelligenceHide => 'この案内を非表示';
	@override String get appleIntelligenceHideLabel => 'Apple Intelligenceについての案内を非表示';
	@override String get appleIntelligenceHidden => 'Apple Intelligenceについての案内は非表示になっています。';
	@override String get appleIntelligenceShow => '再表示';
	@override String get appleIntelligenceShowLabel => 'Apple Intelligenceについての案内を再表示';
	@override String get unreadableFolder => 'brainrotがこのフォルダを読み取れなかったため、どれだけあるか分かりません。';
	@override String unityRow({required Object name}) => 'Unityプロジェクト「${name}」のLibrary';
	@override String get unityOffer => 'Unityプロジェクトがある場合は、それが入っているフォルダを選ぶと、各プロジェクトのLibraryフォルダを消去できます。';
	@override String get chooseFolder => 'フォルダを選択…';
	@override String unityFolders({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ja'))(n,
		other: '次のフォルダで、${count}階層下までUnityプロジェクトを探します。',
	);
	@override String get addFolder => 'フォルダを追加…';
	@override String get removeFolder => '外す';
	@override String removeFolderLabel({required Object folder}) => '${folder}を、Unityプロジェクトを探すフォルダから外す';
	@override String unityNoneFound({required Object size}) => 'Libraryフォルダが${size}以上のUnityプロジェクトは見つかりませんでした。';
	@override late final _Translations$volume$folderTrouble$ja folderTrouble = _Translations$volume$folderTrouble$ja._(_root);
	@override late final _Translations$volume$folderRefused$ja folderRefused = _Translations$volume$folderRefused$ja._(_root);
	@override String get folderChooserMessage => 'Unityプロジェクトが入っているフォルダを選んでください';
	@override String get folderChooserButton => '選択';
	@override String unityLocked({required Object time}) => '消去していません。このプロジェクトにはTemp/UnityLockfileがあります。Unityが開いているしるしで、Unityが異常終了して残したものかどうか確認できません。Unityを終了してから、もう一度お試しください。Unityが異常終了したばかりの場合は、${time}後にもう一度お試しください。';
}

// Path: ui.group
class _Translations$ui$group$ja implements Translations$ui$group$vi {
	_Translations$ui$group$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get work => '仕事';
	@override String get distracting => '気が散るもの';
	@override String get other => 'その他';
}

// Path: ui.focusType
class _Translations$ui$focusType$ja implements Translations$ui$focusType$vi {
	_Translations$ui$focusType$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get work => '仕事';
	@override String get study => '勉強';
	@override String get creative => '創作';
	@override String get general => '集中';
	@override String get pomodoro => 'ポモドーロ';
	@override String get deepWork => 'ディープワーク';
	@override String get meeting => '会議';
	@override String get activeBreak => '休憩';
}

// Path: ui.achievement
class _Translations$ui$achievement$ja implements Translations$ui$achievement$vi {
	_Translations$ui$achievement$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get focusStarter => '好調なスタート：集中セッション5回。';
	@override String get focusMaster => '集中の達人：セッション10回。';
	@override String get deepWorker => 'ディープワーク：今日は2時間集中しました。';
	@override String get focusLegend => '伝説級：20回以上の連続セッション。';
}

// Path: background.sort
class _Translations$background$sort$ja implements Translations$background$sort$vi {
	_Translations$background$sort$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get cpu => 'CPU';
	@override String get memory => 'メモリ';
	@override String get background => 'バックグラウンド';
}

// Path: background.heat
class _Translations$background$heat$ja implements Translations$background$heat$vi {
	_Translations$background$heat$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get normal => '通常';
	@override String get warm => 'やや高い';
	@override String get hot => '高い';
	@override String get veryHot => '非常に高い';
}

// Path: history.yesterday
class _Translations$history$yesterday$ja implements Translations$history$yesterday$vi {
	_Translations$history$yesterday$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String workAndTotal({required Object work, required Object total}) => '昨日の仕事は<work>${work}</work>、Macの使用は合計<total>${total}</total>でした。';
	@override String noWorkButTotal({required Object total}) => '昨日は仕事の時間がありませんでした。Macの使用は合計<total>${total}</total>でした。';
	@override String work({required Object work}) => '昨日の仕事は<work>${work}</work>でした。';
	@override String get noWork => '昨日は仕事の時間がありませんでした。';
	@override String total({required Object total}) => '昨日のMacの使用は<total>${total}</total>でした。';
}

// Path: history.thatDay
class _Translations$history$thatDay$ja implements Translations$history$thatDay$vi {
	_Translations$history$thatDay$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String workAndTotal({required Object work, required Object total}) => 'この日の仕事は<work>${work}</work>、Macの使用は合計<total>${total}</total>でした。';
	@override String noWorkButTotal({required Object total}) => 'この日は仕事の時間がありませんでした。Macの使用は合計<total>${total}</total>でした。';
	@override String work({required Object work}) => 'この日の仕事は<work>${work}</work>でした。';
	@override String get noWork => 'この日は仕事の時間がありませんでした。';
	@override String total({required Object total}) => 'この日のMacの使用は<total>${total}</total>でした。';
}

// Path: volume.groupTitle
class _Translations$volume$groupTitle$ja implements Translations$volume$groupTitle$vi {
	_Translations$volume$groupTitle$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get clearNow => 'すぐに消去できます';
	@override String get reviewFirst => '先に確認が必要です';
	@override String get advice => 'macOSだけが消去できます';
}

// Path: volume.groupMeaning
class _Translations$volume$groupMeaning$ja implements Translations$volume$groupMeaning$vi {
	_Translations$volume$groupMeaning$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get clearNow => '必要になれば自動的に作り直されます。次のビルドやダウンロードが遅くなるだけです。';
	@override String get reviewFirst => 'データや、手作業で入れ直すものが含まれています。確認してから、それぞれのアプリで容量を減らしてください。';
	@override String get advice => 'このアプリがこれらのファイルを削除することはなく、消去できる容量にも含めていません。';
}

// Path: volume.dockerPruneMeaning
class _Translations$volume$dockerPruneMeaning$ja implements Translations$volume$dockerPruneMeaning$vi {
	_Translations$volume$dockerPruneMeaning$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String images({required Object button}) => '「${button}」で削除されるのは、未使用で名前のないイメージだけです。';
	@override String cache({required Object button}) => '「${button}」で削除されるのは、未使用のビルドキャッシュだけです。';
	@override String both({required Object button}) => '「${button}」で削除されるのは、未使用で名前のないイメージと未使用のビルドキャッシュだけです。';
}

// Path: volume.dockerConfirmBody
class _Translations$volume$dockerConfirmBody$ja implements Translations$volume$dockerConfirmBody$vi {
	_Translations$volume$dockerConfirmBody$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String images({required Object images}) => '未使用で名前のないイメージ（${images}）を完全に削除します。この操作は取り消せません。削除したイメージは、再びビルドするかプルする必要があります。コンテナ、名前のあるイメージ、ボリュームはそのまま残ります。';
	@override String cache({required Object cache}) => '未使用のビルドキャッシュ（${cache}）を完全に削除します。この操作は取り消せません。コンテナ、名前のあるイメージ、ボリュームはそのまま残ります。';
	@override String both({required Object images, required Object cache}) => '未使用で名前のないイメージ（${images}）と未使用のビルドキャッシュ（${cache}）を完全に削除します。この操作は取り消せません。削除したイメージは、再びビルドするかプルする必要があります。コンテナ、名前のあるイメージ、ボリュームはそのまま残ります。';
}

// Path: volume.leftReason
class _Translations$volume$leftReason$ja implements Translations$volume$leftReason$vi {
	_Translations$volume$leftReason$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get permission => 'アクセス権がない';
	@override String get busy => '使用中';
	@override String get otherVolume => '別のディスクにある';
	@override String get unsafe => '想定と違う';
	@override String get unknown => 'その他のエラー';
}

// Path: volume.folderTrouble
class _Translations$volume$folderTrouble$ja implements Translations$volume$folderTrouble$vi {
	_Translations$volume$folderTrouble$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get missing => 'このフォルダはもうありません';
	@override String get unreadable => 'macOSが読み取りを拒否';
	@override String get unsafe => '自分の実際のフォルダではなくなりました';
}

// Path: volume.folderRefused
class _Translations$volume$folderRefused$ja implements Translations$volume$folderRefused$vi {
	_Translations$volume$folderRefused$ja._(this._root);

	final TranslationsJa _root; // ignore: unused_field

	// Translations
	@override String get home => '追加していません。ホームフォルダそのものか、ホームフォルダを含むフォルダです。このアプリがホームフォルダ全体を探すことはありません。プロジェクトが入っているフォルダを選んでください。';
	@override String get outside => '追加していません。このフォルダはホームフォルダの外か、別のディスクにあります。このアプリが消去するのはホームフォルダの中だけです。';
	@override String protected({required Object trash}) => '追加していません。このフォルダは~/Libraryか「${trash}」の中にあります。そこにはプログラムのデータがあり、macOSが保護しています。';
	@override String get unusable => '追加していません。自分の実際のフォルダではありません。';
	@override String get unreadable => '追加していません。macOSがbrainrotによるこのフォルダの読み取りを許可していません。brainrotにこのフォルダへのアクセスを許可するかmacOSに尋ねられたら、許可してからもう一度選んでください。';
}
