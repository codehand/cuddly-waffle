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
class TranslationsEn with BaseTranslations<AppLocale, Translations> implements Translations {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <en>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final TranslationsEn _root = this; // ignore: unused_field

	@override 
	TranslationsEn $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsEn(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$ui$en ui = _Translations$ui$en._(_root);
	@override late final _Translations$format$en format = _Translations$format$en._(_root);
	@override late final _Translations$macos$en macos = _Translations$macos$en._(_root);
	@override late final _Translations$background$en background = _Translations$background$en._(_root);
	@override late final _Translations$focus$en focus = _Translations$focus$en._(_root);
	@override late final _Translations$history$en history = _Translations$history$en._(_root);
	@override late final _Translations$input$en input = _Translations$input$en._(_root);
	@override late final _Translations$menuBar$en menuBar = _Translations$menuBar$en._(_root);
	@override late final _Translations$rules$en rules = _Translations$rules$en._(_root);
	@override late final _Translations$volume$en volume = _Translations$volume$en._(_root);
}

// Path: ui
class _Translations$ui$en implements Translations$ui$vi {
	_Translations$ui$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get day => 'Day';
	@override String get week => 'Week';
	@override String get month => 'Month';
	@override String get rules => 'Apps and rules';
	@override String get focus => 'Focus';
	@override String get zoomLabel => 'View';
	@override late final _Translations$ui$group$en group = _Translations$ui$group$en._(_root);
	@override late final _Translations$ui$focusType$en focusType = _Translations$ui$focusType$en._(_root);
	@override String get healthScore => 'Health score';
	@override String get appsUsed => 'Apps used';
	@override String get wholeDay => 'The whole day';
	@override String get pickBlock => 'Click a block on the strip for details.';
	@override String get changeGroup => 'Change group';
	@override String get setLimit => 'Set a limit';
	@override String get showLess => 'Show less';
	@override String showMore({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Show ${count} more app, ${time}',
		other: 'Show ${count} more apps, ${time}',
	);
	@override String moreApps({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'And ${count} more app, ${time}',
		other: 'And ${count} more apps, ${time}',
	);
	@override String changeGroupOf({required Object app, required Object group}) => 'Change the group of ${app}, now ${group}';
	@override String appTooltip({required Object app, required Object time, required Object group}) => '${app}: ${time}, ${group}';
	@override String daySentence({required Object work, required Object total}) => 'You spent <work>${work}</work> on work, out of <total>${total}</total> on your Mac.';
	@override String daySentenceWithoutWork({required Object total}) => 'You\'ve spent <total>${total}</total> on your Mac, none of it on work yet.';
	@override String get emptyDaySentence => 'Nothing has been recorded yet today.';
	@override String get emptyDayBody => 'The strip fills up as you use your Mac.';
	@override String get permissionSentence => 'Your time on this Mac can\'t be recorded yet.';
	@override String get permissionTitle => 'Your time isn\'t being recorded';
	@override String permissionReason({required Object systemSettings, required Object privacyAndSecurity}) => 'macOS doesn\'t let this app see which app you have open. To turn recording on, open ${systemSettings}, choose ${privacyAndSecurity}, then:';
	@override String permissionStepDeviceControl({required Object deviceControl}) => 'Under ${deviceControl}, turn on brainrot.';
	@override String permissionStepAutomation({required Object automation}) => 'Under ${automation}, let brainrot control System Events.';
	@override String get away => 'Away';
	@override String span({required Object start, required Object end}) => '${start} to ${end}';
	@override String block({required Object group, required Object span}) => '${group}: ${span}';
	@override String session({required Object type, required Object span}) => '${type} session: ${span}';
	@override String sessionWithScore({required Object type, required Object span, required Object score}) => '${type} session: ${span}, score ${score}';
	@override String plannedSession({required Object type, required Object span}) => 'Coming up: ${type}, ${span}';
	@override String stripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Day strip, ${count} block',
		other: 'Day strip, ${count} blocks',
	);
	@override String blockTitle({required Object group, required Object time}) => '${group}, ${time}';
	@override String blockTimes({required Object span, required Object time}) => '${span}, ${time} on your Mac.';
	@override String blockSession({required Object type}) => 'Focus session: ${type}.';
	@override String blockSessionWithScore({required Object type, required Object score}) => 'Focus session: ${type}, score ${score}.';
	@override String get understood => 'Got it';
	@override String get newAchievement => 'New achievement';
	@override String timeInApp({required Object time, required Object app}) => '${time} in ${app}';
	@override String focusStreak({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} focus session so far today.',
		other: '${count} focus sessions in a row today.',
	);
	@override late final _Translations$ui$achievement$en achievement = _Translations$ui$achievement$en._(_root);
	@override Map<String, String> get reminderMessage => {
		'subtle_time_check': 'Keep going, or stop here?',
		'subtle_breath': 'Pause for a moment and take a deep breath.',
		'gentle_focus_reminder': 'What did you open this app for?',
		'gentle_time_awareness': 'Keep going, or take a short break?',
		'mindful_intention': 'Before you go on, what do you want to get done?',
		'mindful_check_in': 'How do you feel? Is this helping you?',
		'reflective_purpose': 'What would you be glad to have finished today?',
		'reflective_values': 'Is this really what you want to spend your time on?',
	};
	@override Map<String, List<String>> get reminderSuggestions => {
		'gentle_focus_reminder': [
			'Just a quick look',
			'5 minutes',
			'One specific task',
		],
		'gentle_time_awareness': [
			'10 more minutes',
			'A short break',
			'Switch to something else',
		],
		'mindful_intention': [
			'Learn something new',
			'Talk to someone',
			'Have a bit of fun',
			'Look up one specific thing',
		],
		'mindful_check_in': [
			'All good, keep going',
			'Time for a break',
			'Switch to something more useful',
		],
		'reflective_purpose': [
			'Work on something of your own',
			'Call a friend',
			'Learn something new',
			'Take care of yourself',
		],
		'reflective_values': [
			'Yes, this matters',
			'Maybe, but keep an eye on it',
			'No, do something else',
		],
	};
}

// Path: format
class _Translations$format$en implements Translations$format$vi {
	_Translations$format$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get underOneMinute => 'less than a minute';
	@override String hours({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} hour',
		other: '${count} hours',
	);
	@override String minutes({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} minute',
		other: '${count} minutes',
	);
	@override String seconds({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} second',
		other: '${count} seconds',
	);
	@override String hoursAndMinutes({required Object hours, required Object minutes}) => '${hours} ${minutes}';
	@override String minutesAndSeconds({required Object minutes, required Object seconds}) => '${minutes} ${seconds}';
	@override String get shortUnderOneMinute => '<1m';
	@override String shortMinutes({required Object minutes}) => '${minutes}m';
	@override String shortHours({required Object hours}) => '${hours}h';
	@override String shortHoursAndMinutes({required Object hours, required Object minutes}) => '${hours}h ${minutes}m';
	@override String hourOfDay({required Object hour}) => '${hour}:00';
	@override String get datePattern => 'EEEE, MMMM d';
	@override String get datePatternWithYear => 'EEEE, MMMM d, y';
	@override String get monthPattern => 'MMMM y';
	@override List<String> get shortWeekdays => [
		'Mon',
		'Tue',
		'Wed',
		'Thu',
		'Fri',
		'Sat',
		'Sun',
	];
	@override String get listComma => ', ';
	@override String get listAnd => ' and ';
	@override String get sentenceSpace => ' ';
	@override String gigabytes({required Object number}) => '${number} GB';
	@override String megabytes({required Object number}) => '${number} MB';
	@override String kilobytes({required Object number}) => '${number} KB';
	@override String bytes({required Object number}) => '${number} B';
	@override String celsius({required Object degrees}) => '${degrees} °C';
}

// Path: macos
class _Translations$macos$en implements Translations$macos$vi {
	_Translations$macos$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get systemSettings => 'System Settings';
	@override String get privacyAndSecurity => 'Privacy & Security';
	@override String get deviceControl => 'Device Control and Data Access';
	@override String get automation => 'Automation';
	@override String get notifications => 'Notifications';
	@override String get trash => 'Trash';
	@override String get appleIntelligenceAndSiri => 'Apple Intelligence & Siri';
	@override String get writingTools => 'Writing Tools';
	@override String get fullDiskAccess => 'Full Disk Access';
}

// Path: background
class _Translations$background$en implements Translations$background$vi {
	_Translations$background$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get place => 'Background';
	@override String headline({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		zero: 'No apps are running in the background.',
		one: '<total>${count} app</total> is running in the background.',
		other: '<total>${count} apps</total> are running in the background.',
	);
	@override String get reading => 'Reading the list of apps.';
	@override String get unavailable => 'Background apps can\'t be listed on this Mac.';
	@override String get cpuMeaning => 'CPU time is how long the processor really worked for an app, added up over all cores, so even an app you leave alone can use hours of it.';
	@override String sinceWhen({required Object time}) => 'Today\'s numbers start at ${time}, when this app began measuring.';
	@override String macOSLeftOut({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} process of macOS itself is left out.',
		other: '${count} processes of macOS itself are left out.',
	);
	@override String get approximateMeaning => 'Memory marked ≈ is an estimate.';
	@override String get sortLabel => 'Sort by';
	@override late final _Translations$background$sort$en sort = _Translations$background$sort$en._(_root);
	@override String get columnApp => 'App';
	@override String get columnBackground => 'Background';
	@override String get columnCpu => 'CPU today';
	@override String get columnMemory => 'Memory';
	@override String get notOpenedToday => 'Not opened today';
	@override String get onlyHelpers => 'Helpers only';
	@override String get runsAsSystem => 'runs as root';
	@override String get toolsRow => 'Other tools and services';
	@override String processCount({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} process',
		other: '${count} processes',
	);
	@override String factBackground({required Object time}) => '${time} in the background today';
	@override String factCpu({required Object time}) => 'CPU ${time}';
	@override String factMemory({required Object memory}) => 'memory ${memory}';
	@override String dayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} background app, ${app} ${memory}',
		other: '${count} background apps, ${app} ${memory}',
	);
	@override String pastDayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'That day: ${count} background app, ${app} ${memory}',
		other: 'That day: ${count} background apps, ${app} ${memory}',
	);
	@override String get openPlace => 'Background apps and storage';
	@override String get processor => 'Processor';
	@override String hottestToday({required Object temperature, required Object time}) => 'highest today ${temperature} at ${time}';
	@override String get temperature => 'Temperature';
	@override late final _Translations$background$heat$en heat = _Translations$background$heat$en._(_root);
	@override String highestLevelToday({required Object level, required Object time}) => 'highest today was ${level}, at ${time}';
	@override String get temperatureStrip => 'Processor temperature today';
	@override String get levelStrip => 'Your Mac\'s temperature today';
	@override String hourValue({required Object hour, required Object value}) => '${hour}, ${value}';
	@override String hourRange({required Object hour, required Object low, required Object high}) => '${hour}, ${low} to ${high}';
	@override String hourNotMeasured({required Object hour}) => '${hour}, not measured';
	@override String stripStep({required Object span, required Object value}) => '${span}, ${value}';
}

// Path: focus
class _Translations$focus$en implements Translations$focus$vi {
	_Translations$focus$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get chooserEyebrow => 'Focus';
	@override String get chooserHeadline => 'Start a focus session.';
	@override String get sessionKindLabel => 'Kind of session';
	@override String get freeLength => 'Custom';
	@override String get lengthLabel => 'Length';
	@override String get shorter => '5 minutes shorter';
	@override String get longer => '5 minutes longer';
	@override String get distractingAppsTitle => 'Counts as a distraction';
	@override String get modeChosen => 'Chosen apps';
	@override String get modeAllOthers => 'All other apps';
	@override String get modeChosenHint => 'The apps you choose count as a distraction.';
	@override String get modeAllOthersHint => 'Every app except the ones you choose counts as a distraction.';
	@override String get noBlocking => 'No app is blocked. Opening a distracting one only lowers the score.';
	@override String get noAppsChosen => 'No app is chosen, so the session won\'t get a score.';
	@override String get noAppsToOffer => 'There are no recorded apps to choose from yet.';
	@override String get start => 'Start';
	@override String get planForLater => 'Plan…';
	@override String kindWithLength({required Object type, required Object length}) => '${type} · ${length}';
	@override String startLabel({required Object type, required Object length}) => 'Start ${type}, ${length}';
	@override String sessionStripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Strip of the focus session, ${count} distraction',
		other: 'Strip of the focus session, ${count} distractions',
	);
	@override String appCounts({required Object app}) => '${app}, counts as a distraction';
	@override String appDoesNotCount({required Object app}) => '${app}, doesn\'t count as a distraction';
	@override String runningEyebrow({required Object type, required Object length}) => '${type}, ${length}';
	@override String get remaining => 'Time left';
	@override String remainingInApp({required Object app}) => 'Time left · You\'re in <app>${app}</app>';
	@override String get pausedNow => 'Paused';
	@override String get pause => 'Pause';
	@override String get resume => 'Resume';
	@override String get end => 'End';
	@override String get noDistractionsYet => 'No distractions so far.';
	@override String get notTracked => 'Distractions aren\'t tracked in this session.';
	@override String distractionLine({required num n, required Object count, required Object time, required Object apps}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} distraction, ${time} in total: ${apps}',
		other: '${count} distractions, ${time} in total: ${apps}',
	);
	@override String countsAsDistraction({required Object apps}) => 'Counts as a distraction: ${apps}';
	@override String allExceptAllowed({required Object apps}) => 'Counts as a distraction: every app except ${apps}';
	@override String pausedFor({required Object time}) => 'Paused for ${time}.';
	@override String machineSlept({required Object time}) => 'Your Mac slept for ${time}; that time doesn\'t count.';
	@override String minuteAxis({required Object minutes}) => '${minutes} min';
	@override String remainingLabel({required Object time}) => '${time} left';
	@override String headerRunning({required Object clock}) => 'Focus · ${clock}';
	@override String get headerPaused => 'Paused';
	@override String headerRunningLabel({required Object time}) => 'A focus session is running, ${time} left. Open the session.';
	@override String get resultEyebrow => 'Session finished';
	@override String resultHeadline({required Object time}) => 'You focused for <work>${time}</work>.';
	@override String resultScore({required Object score}) => 'Score: ${score}';
	@override String get resultNoScore => 'No score: distractions weren\'t tracked.';
	@override String get resultNoDistractions => 'No distractions.';
	@override String get endedEarly => 'The session ended before reaching its goal.';
	@override String endedBySleep({required Object time}) => 'Your Mac slept too long, so the session ended at ${time}.';
	@override String reachedTarget({required Object length}) => 'You reached your goal of ${length}.';
	@override String get backToDay => 'Back to Day';
	@override String get newSession => 'New session';
	@override String finishedTitle({required Object type}) => 'Session finished: ${type}';
	@override String finishedBody({required Object time}) => 'You focused for ${time}.';
	@override String finishedBodyWithScore({required Object time, required Object score}) => 'You focused for ${time}, score ${score}.';
	@override String stoppedTitle({required Object type}) => 'Session stopped: ${type}';
	@override String upcomingToday({required Object type, required Object time, required Object length}) => 'Coming up: <type>${type}</type> at ${time}, ${length}';
	@override String upcomingTomorrow({required Object type, required Object time, required Object length}) => 'Coming up: <type>${type}</type> tomorrow at ${time}, ${length}';
	@override String get today => 'Today';
	@override String get tomorrow => 'Tomorrow';
	@override String get edit => 'Edit';
	@override String get delete => 'Delete';
	@override String get save => 'Save';
	@override String get cancel => 'Cancel';
	@override String get planTitle => 'Plan a focus session';
	@override String get planTimeLabel => 'Starts at';
	@override String get earlier15 => '15 minutes earlier';
	@override String get later15 => '15 minutes later';
	@override String get timeFieldLabel => 'Start time, for example 16:00';
	@override String get timeInvalid => 'This isn\'t a valid time.';
	@override String get timeInPast => 'This time has passed.';
	@override String get planSaved => 'Planned.';
	@override String planToday({required Object type, required Object time, required Object length}) => '${type} at ${time}, ${length}';
	@override String planTomorrow({required Object type, required Object time, required Object length}) => '${type} tomorrow at ${time}, ${length}';
	@override String editOf({required Object plan}) => 'Edit ${plan}';
	@override String deleteOf({required Object plan}) => 'Delete ${plan}';
	@override String planDueTitle({required Object type}) => 'Time for your session: ${type}';
	@override String get planDueBody => 'Open Focus to start it, or do nothing and the plan disappears.';
	@override String planDueBanner({required Object type, required Object time}) => 'Time for your session: ${type} (${time}).';
	@override String startPlanned({required Object type}) => 'Start ${type}';
	@override String get skipPlanned => 'Skip';
}

// Path: history
class _Translations$history$en implements Translations$history$vi {
	_Translations$history$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get previousDay => 'Previous day';
	@override String get nextDay => 'Next day';
	@override String get today => 'Today';
	@override String get previousMonth => 'Previous month';
	@override String get nextMonth => 'Next month';
	@override String get thisMonth => 'This month';
	@override late final _Translations$history$yesterday$en yesterday = _Translations$history$yesterday$en._(_root);
	@override late final _Translations$history$thatDay$en thatDay = _Translations$history$thatDay$en._(_root);
	@override String get onlyScoreLeft => 'Only the health score is left for this day.';
	@override String get nothingKnown => 'There is no data for this day.';
	@override String get storedTitle => 'What is still stored';
	@override String storedReason({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'The details of each app are kept for ${count} day. After that, only the totals and the health score remain.',
		other: 'The details of each app are kept for ${count} days. After that, only the totals and the health score remain.',
	);
	@override String get workUnknown => 'How long you worked that day isn\'t known.';
	@override String get screenTime => 'On your Mac';
	@override String get lastSevenDays => 'Last 7 days';
	@override String get workColumn => 'Work';
	@override String get scoreColumn => 'Score';
	@override String get noDetails => 'Only totals are left';
	@override String get averageScore => 'Average score';
	@override String weekRow({required Object weekday, required Object day}) => '${weekday} ${day}';
	@override String weekPeak({required Object start, required Object end, required Object share}) => 'You work most from <work>${start}:00 to ${end}:00</work>, ${share}% of the week\'s work.';
	@override String weekWork({required Object work}) => 'You worked <work>${work}</work>.';
	@override String get weekNoWork => 'No time spent on work yet.';
	@override String get weekEmpty => 'Nothing has been recorded yet.';
	@override String monthWork({required num n, required Object work, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '<work>${work}</work> of work over ${count} day with data.',
		other: '<work>${work}</work> of work over ${count} days with data.',
	);
	@override String monthWorkOfSomeDays({required num n, required Object work, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '<work>${work}</work> of work over ${count} day.',
		other: '<work>${work}</work> of work over ${count} days.',
	);
	@override String monthAverageScore({required Object score}) => 'Your average health score is <total>${score}</total>.';
	@override String get thisMonthEmpty => 'Nothing has been recorded yet this month.';
	@override String get monthEmpty => 'There is no data for this month.';
	@override String score({required Object score}) => 'Score ${score}';
	@override String olderDays({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Strips are kept for ${count} day; after that, only the work time and the health score remain.',
		other: 'Strips are kept for ${count} days; after that, only the work time and the health score remain.',
	);
	@override String daysWithoutWorkTime({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'The work time of ${count} day isn\'t known.',
		other: 'The work time of ${count} days isn\'t known.',
	);
	@override String get factNoWork => 'No time spent on work';
	@override String factWork({required Object time}) => 'Work ${time}';
	@override String factTotal({required Object time}) => 'On your Mac ${time}';
	@override String factScore({required Object score}) => 'Health score ${score}';
	@override String get factNothing => 'No data';
}

// Path: input
class _Translations$input$en implements Translations$input$vi {
	_Translations$input$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String opens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Opened ${count} time',
		other: 'Opened ${count} times',
	);
	@override String keyPresses({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} key',
		other: '${count} keys',
	);
	@override String mouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} mouse click',
		other: '${count} mouse clicks',
	);
	@override String typingTime({required Object time}) => 'typing ${time}';
	@override String mouseTime({required Object time}) => 'mouse ${time}';
	@override String get noData => 'no keyboard or mouse data';
	@override String appOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Apps opened ${count} time',
		other: 'Apps opened ${count} times',
	);
	@override String dayTimes({required Object typing, required Object mouse}) => 'Typing ${typing} · mouse ${mouse}';
	@override String shortOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} open',
		other: '${count} opens',
	);
	@override String shortMouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} click',
		other: '${count} clicks',
	);
	@override String shortTypingTime({required Object time}) => 'typing ${time}';
	@override String shortMouseTime({required Object time}) => 'mouse ${time}';
	@override String asSentence({required Object facts}) => '${facts}.';
	@override String get privacyLabel => 'Keyboard and mouse';
	@override String get privacyValue => 'Only counted';
	@override String get privacyMeaning => 'The app counts key presses and clicks. It never records which keys you press.';
}

// Path: menuBar
class _Translations$menuBar$en implements Translations$menuBar$vi {
	_Translations$menuBar$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get open => 'Open brainrot';
	@override String get quit => 'Quit';
	@override String get start25 => 'Focus for 25 minutes';
	@override String get openApp => 'Open app';
	@override String working({required Object time}) => 'Work: ${time}';
	@override String get nothingYet => 'No time spent on work yet';
	@override String get pause => 'Pause';
	@override String get resume => 'Resume';
	@override String get end => 'End';
	@override String remaining({required Object clock}) => '${clock} left';
	@override String pausedRemaining({required Object clock}) => 'Paused, ${clock} left';
	@override String itemLabel({required Object time}) => 'brainrot, work ${time}';
	@override String runningItemLabel({required Object type, required Object remaining}) => '${type}, ${remaining}';
	@override String get stripLabelEmpty => 'Today\'s strip, no data yet';
	@override String stripLabel({required Object work, required Object total}) => 'Today\'s strip: work ${work}, on your Mac ${total}';
	@override String get screenOff => 'Turn off screen';
	@override String screenOffIn({required Object time}) => 'Screen turns off in ${time}. Click to cancel.';
	@override String get screenOffFailed => 'Couldn\'t turn off the screen. macOS didn\'t carry out the command.';
	@override String limitNearTitle({required Object app}) => 'Time is almost up for ${app}';
	@override String limitNearBody({required Object time}) => 'You have ${time} left of today\'s limit.';
	@override String limitOverTitle({required Object app}) => 'Time is up for ${app}';
	@override String get limitReachedBody => 'You have used up today\'s limit.';
	@override String limitOverBody({required Object time}) => '${time} over today\'s limit.';
	@override String get notificationsOffTitle => 'Notifications are off';
	@override String notificationsOffBody({required Object systemSettings, required Object notifications}) => 'Turn them on in ${systemSettings} › ${notifications} › brainrot to get reminders while the window is hidden.';
}

// Path: rules
class _Translations$rules$en implements Translations$rules$vi {
	_Translations$rules$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'One row per app. Set everything here.';
	@override String get searchHint => 'Find an app';
	@override String get columnApp => 'App';
	@override String get columnGroup => 'Group';
	@override String get columnLimit => 'Limit per day';
	@override String get columnReminder => 'Remind after';
	@override String get columnToday => 'Today';
	@override String get none => 'None';
	@override String get emptyTable => 'No apps recorded yet. The table fills up as you use your Mac.';
	@override String get noMatches => 'No app matches.';
	@override String showMoreApps({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Show ${count} more app',
		other: 'Show ${count} more apps',
	);
	@override String groupOf({required Object app}) => 'Group of ${app}';
	@override String limitOf({required Object app}) => 'Limit per day for ${app}';
	@override String reminderOf({required Object app}) => 'Reminder for ${app}';
	@override String cellLabel({required Object what, required Object value}) => '${what}: ${value}';
	@override String todayOf({required Object app, required Object time}) => '${app} today: ${time}';
	@override String get workHoursOnly => 'Only during work hours';
	@override String get workHoursMeaning => 'Reminds you from 9:00 to 17:00, Monday to Friday.';
	@override String reminderAfter({required Object time}) => '${time}';
	@override String reminderInWorkHours({required Object time}) => '${time} · work hours';
	@override String get tracking => 'Tracking';
	@override String get trackingOn => 'On';
	@override String get trackingOff => 'Paused';
	@override String get idleLabel => 'Count as away after';
	@override String get keepLabel => 'Data is kept for';
	@override String keepValue({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} day',
		other: '${count} days',
	);
	@override String get keepMeaning => 'Older details are deleted; totals and scores stay.';
	@override String get language => 'Language';
	@override String get languageOfMac => 'Same as Mac';
	@override String get notifications => 'Notifications';
	@override String get notificationsOn => 'On';
	@override String get notificationsOff => 'Off';
	@override String get notificationsNotAsked => 'Not on yet';
	@override String get notificationsMeaning => 'For reminders while the window is hidden.';
	@override String get allowNotifications => 'Turn on notifications';
	@override String openSystemSettings({required Object systemSettings}) => 'Open ${systemSettings}';
	@override String get deleteAll => 'Delete all data';
	@override String get deleteTitle => 'Delete all data?';
	@override String get deleteWhat => 'This deletes everything that was recorded: your time on this Mac, key press and mouse click counts, background app figures, the health score of each day, past and planned focus sessions, focus streaks, usage patterns, and the history of reminders and limit warnings. This can\'t be undone.';
	@override String get deleteKept => 'What you\'ve set up stays: app groups, limits, reminders, and settings.';
	@override String get deleteOldVersion => 'The old version of brainrot left its data on this Mac. It isn\'t deleted with the rest. To delete it, delete this in the Finder:';
	@override String get delete => 'Delete';
	@override String get cancel => 'Cancel';
}

// Path: volume
class _Translations$volume$en implements Translations$volume$vi {
	_Translations$volume$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get tab => 'Storage';
	@override String get tabsLabel => 'Parts of this page';
	@override String headline({required Object size}) => 'You can clear about <total>${size}</total>.';
	@override String get firstMeasuring => 'Measuring how much can be cleared.';
	@override String get unavailable => 'Storage can\'t be measured on this Mac.';
	@override String get approximateMeaning => 'The numbers are estimates: files shared through hard links or APFS clones free up less when they are deleted.';
	@override String measuredWhen({required Object time}) => 'Measured at ${time}.';
	@override String get measuringNow => 'Measuring…';
	@override String get remeasure => 'Measure again';
	@override String diskUsed({required Object size}) => '${size} used';
	@override String diskClearable({required Object size}) => '${size} of it can be cleared';
	@override String diskFree({required Object size}) => '${size} free';
	@override String diskBarLabel({required Object used, required Object clearable, required Object free}) => 'Disk: ${used}, ${clearable}, ${free}';
	@override late final _Translations$volume$groupTitle$en groupTitle = _Translations$volume$groupTitle$en._(_root);
	@override late final _Translations$volume$groupMeaning$en groupMeaning = _Translations$volume$groupMeaning$en._(_root);
	@override String get emptyGroup => 'Nothing worth mentioning.';
	@override String showMore({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Show ${count} more item, ${size}',
		other: 'Show ${count} more items, ${size}',
	);
	@override String get showLess => 'Show less';
	@override String get clearButton => 'Clear';
	@override String get openInFinder => 'Open in Finder';
	@override String clearButtonLabel({required Object name}) => 'Clear ${name}';
	@override String clearQuestion({required Object name}) => 'Clear ${name}?';
	@override String openInFinderLabel({required Object name}) => 'Open ${name} in Finder';
	@override String rowLabel({required Object name, required Object size}) => '${name}, ${size}';
	@override String get unreadable => 'macOS denied access';
	@override String unreadableMeaning({required Object button, required Object systemSettings, required Object privacyAndSecurity, required Object fullDiskAccess}) => 'macOS didn\'t let brainrot read this folder, because it belongs to another program, so its size is unknown. If you chose not to allow it when macOS asked, that answer holds until brainrot quits. To be asked again, quit brainrot, open it again and press “${button}”. In ${systemSettings}, only ${privacyAndSecurity} › ${fullDiskAccess} opens this folder, along with far more than that, and brainrot works without it.';
	@override String get asking => 'macOS is asking you';
	@override String get askingMeaning => 'macOS is asking whether brainrot may access data from other apps, because this folder belongs to another program. Look for its question, which may be behind another window. Until you answer, the size here is unknown.';
	@override String get askingReason => 'brainrot looks into the cache of macOS photo analysis to measure the unfinished copies left behind there, and clears them only when you ask. They hold no photos or documents.';
	@override Map<String, String> get entryName => {
		'go-build': 'Go build cache',
		'go-mod': 'Downloaded Go modules',
		'gradle': 'Gradle cache',
		'npm-cache': 'npm cache',
		'npx': 'Packages run with npx',
		'uv': 'uv cache',
		'bun': 'Bun cache',
		'updaters': 'Leftover app updates',
		'homebrew': 'Homebrew cache',
		'goimports': 'goimports cache',
		'electron': 'Electron cache',
		'electron-builder': 'electron-builder cache',
		'pip': 'pip cache',
		'pnpm': 'pnpm cache',
		'xcode-derived': 'Xcode build cache',
		'claude-vm': 'Virtual machine of the Claude app',
		'android-avd': 'Android emulators',
		'codex-runtimes': 'Codex runtimes',
		'codebase-memory': 'codebase-memory index',
		'playwright': 'Playwright browsers',
		'photo-analysis': 'Unfinished copies from macOS photo analysis',
		'simulators': 'Xcode iOS simulators',
		'docker': 'Docker',
		'chrome': 'Chrome cache',
		'puppeteer': 'Puppeteer browsers',
		'camoufox': 'Camoufox browser',
		'camoucat': 'Camoucat browser',
		'claude-code': 'Old versions of Claude Code',
		'unity-library': 'Library folders of Unity projects',
		'tmp': 'Large folders in /private/tmp',
		'apple-intelligence': 'Apple Intelligence models',
	};
	@override Map<String, String> get entryObject => {
		'go-build': 'the Go build cache',
		'go-mod': 'the downloaded Go modules',
		'gradle': 'the Gradle cache',
		'npm-cache': 'the npm cache',
		'npx': 'the packages run with npx',
		'uv': 'the uv cache',
		'bun': 'the Bun cache',
		'updaters': 'the leftover app updates',
		'homebrew': 'the Homebrew cache',
		'goimports': 'the goimports cache',
		'electron': 'the Electron cache',
		'electron-builder': 'the electron-builder cache',
		'pip': 'the pip cache',
		'pnpm': 'the pnpm cache',
		'xcode-derived': 'the Xcode build cache',
		'claude-vm': 'the virtual machine of the Claude app',
		'android-avd': 'the Android emulators',
		'codex-runtimes': 'the Codex runtimes',
		'codebase-memory': 'the codebase-memory index',
		'playwright': 'the Playwright browsers',
		'photo-analysis': 'the unfinished copies from macOS photo analysis',
		'simulators': 'the Xcode iOS simulators',
		'docker': 'Docker',
		'chrome': 'the Chrome cache',
		'puppeteer': 'the Puppeteer browsers',
		'camoufox': 'the Camoufox browser',
		'camoucat': 'the Camoucat browser',
		'claude-code': 'the old versions of Claude Code',
		'unity-library': 'the Library folder of this Unity project',
		'tmp': 'the large folders in /private/tmp',
		'apple-intelligence': 'the Apple Intelligence models',
	};
	@override Map<String, String> get consequence => {
		'go-build': 'Go builds everything from scratch; the next build takes longer.',
		'go-mod': 'Go downloads the modules again when it needs them; for private ones you need access.',
		'gradle': 'Gradle downloads and rebuilds what it needs.',
		'npm-cache': 'npm downloads packages again when it needs them.',
		'npx': 'npx downloads the packages again the next time you run them. Packages in use are kept.',
		'uv': 'uv downloads packages again when it needs them.',
		'bun': 'Bun downloads packages again when it needs them.',
		'updaters': 'An app that is waiting to update downloads its update again.',
		'homebrew': 'Homebrew downloads files again when it needs them.',
		'goimports': 'goimports rebuilds its cache when it runs.',
		'electron': 'Electron is downloaded again when you build an app with it.',
		'electron-builder': 'electron-builder downloads its files again when it packages an app.',
		'pip': 'pip downloads packages again when it needs them.',
		'pnpm': 'pnpm downloads packages again when it needs them.',
		'xcode-derived': 'Xcode builds everything from scratch.',
		'claude-vm': 'This is the virtual machine the Claude app uses; the app would have to download it all again. Free up the space in the Claude app itself.',
		'android-avd': 'These are the Android emulators and the data in them. To delete the ones you don\'t use, open Device Manager in Android Studio.',
		'codex-runtimes': 'These are runtimes that tools have downloaded; the tools download them again when needed.',
		'codebase-memory': 'This is the index of source code that codebase-memory has made; without it, the tool has to index everything again.',
		'playwright': 'Safe to delete, but before the next test run you have to download the browsers again with “npx playwright install”. Only the browsers and tools that Playwright downloaded are deleted; everything else in this folder stays, such as the browser profiles of Playwright MCP, which hold your logins.',
		'photo-analysis': 'Only the unfinished copies of models that macOS photo analysis left behind are deleted; they hold no photos or documents. Finished models stay, and so does any copy that is in use or was written a moment ago.',
		'simulators': 'These are the iOS simulators and the data in them. To delete the ones you don\'t use, open Xcode; “xcrun simctl delete unavailable” only deletes those that your Xcode no longer supports.',
		'docker': 'A deleted image has to be built or pulled again when you need it.',
		'chrome': 'Chrome downloads pages and images again when it needs them; pages load a little slower at first. Bookmarks, history and passwords aren\'t stored here. Quit Chrome before clearing.',
		'puppeteer': 'Safe to delete, but before the next run you have to download the browsers again with “npx puppeteer browsers install”.',
		'camoufox': 'Safe to delete, but before the next run you have to download the browser again, with “python3 -m camoufox fetch” if you use the Python package, or “npx camoufox-js fetch” if you use the npm package camoufox-js. Camoufox is now called Camoucat. The new camoucat packages still use this folder as long as they have no folder of their own; with them, the command is “python3 -m camoucat fetch” or “npx camoucat fetch”.',
		'camoucat': 'Safe to delete, but before the next run you have to download the browser again, with “python3 -m camoucat fetch” if you use the Python package, or “npx camoucat fetch” if you use the npm package.',
		'claude-code': 'Only versions of Claude Code that are no longer used are deleted. The version that the claude command starts stays, and so does any version that is running or was written a moment ago. Claude Code doesn\'t need the old ones; to go back to one, you would have to install it again.',
		'unity-library': 'Unity makes the Library folder again the next time you open the project; that opening is slow, because Unity has to import and compile everything again. Only what is inside Library is deleted; Assets, Packages, ProjectSettings, UserSettings, Build and everything else in the project stay as they are.',
		'tmp': 'These are folders that programs and scripts left in /private/tmp. This app doesn\'t delete them, because it can\'t know whether a script still needs them. Look at them in Finder and delete the ones you are sure you no longer need. macOS also deletes files there by itself once nobody has read or changed them for more than three days.',
		'apple-intelligence': 'macOS removes these models by itself when it needs the space, so after you turn it off, this number may stay the same for a while.',
	};
	@override String get dockerPlace => 'In OrbStack\'s virtual machine';
	@override String dockerSummary({required Object images, required Object cache}) => 'Unused images ${images} · build cache ${cache}';
	@override String dockerVolumes({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} volume has no container right now and holds ${size}. This app doesn\'t delete volumes, because they may hold real data, such as a project\'s database; a volume can only be deleted in OrbStack or with the docker command.',
		other: '${count} volumes have no container right now and hold ${size}. This app doesn\'t delete volumes, because they may hold real data, such as a project\'s database; a volume can only be deleted in OrbStack or with the docker command.',
	);
	@override String dockerPruneButton({required Object size}) => 'Clear ${size}';
	@override String dockerPruneButtonLabel({required Object size}) => 'Clear ${size} of Docker leftovers';
	@override String get dockerPruneLabel => 'Clear Docker leftovers';
	@override String get dockerPruneQuestion => 'Clear Docker leftovers?';
	@override late final _Translations$volume$dockerPruneMeaning$en dockerPruneMeaning = _Translations$volume$dockerPruneMeaning$en._(_root);
	@override late final _Translations$volume$dockerConfirmBody$en dockerConfirmBody = _Translations$volume$dockerConfirmBody$en._(_root);
	@override String get images => 'Images with a name that no container uses';
	@override String get deleteImage => 'Delete';
	@override String deleteImageLabel({required Object image}) => 'Delete image ${image}';
	@override String get imageWithoutTag => 'no tag';
	@override String imageOtherNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} other name',
		other: '${count} other names',
	);
	@override String get createdUnknown => 'created on an unknown date';
	@override String get createdToday => 'created today';
	@override String get createdYesterday => 'created yesterday';
	@override String createdDaysAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'created ${count} day ago',
		other: 'created ${count} days ago',
	);
	@override String createdMonthsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'created ${count} month ago',
		other: 'created ${count} months ago',
	);
	@override String createdYearsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'created more than ${count} year ago',
		other: 'created more than ${count} years ago',
	);
	@override String moreImages({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Show ${count} more image, ${size}',
		other: 'Show ${count} more images, ${size}',
	);
	@override String smallImages({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} more image isn\'t in the list: deleting it would free up hardly any space, because its data is shared with other images or it is very small.',
		other: '${count} more images aren\'t in the list: deleting them one by one would free up hardly any space, because their data is shared with other images or they are very small.',
	);
	@override String get imageDialogTitle => 'Delete image';
	@override String get imageDialogQuestion => 'Delete this image?';
	@override String imageHasNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'The image has ${count} name, and it will be deleted too.',
		other: 'These are ${count} names of the same image. All of them will be deleted.',
	);
	@override String imageConfirmBody({required Object size}) => 'About ${size} that only this image holds will be deleted for good. This can\'t be undone. If you need the image, you will have to pull it again; one that was built on this Mac and never pushed has to be built again.';
	@override String get imageChecking => 'Checking whether a container uses this image…';
	@override String get imageDeleting => 'Deleting the image…';
	@override String imageInUse({required num n, required Object containers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Not deleted: this image is in use by the container ${containers}.',
		other: 'Not deleted: this image is in use by the containers ${containers}.',
	);
	@override String get imageChanged => 'This image has changed since you were asked, so it was left alone. The list has been refreshed.';
	@override String get imageRefused => 'Docker won\'t delete this image; another image or container may need it.';
	@override String get imageSilent => 'Docker isn\'t responding, so nothing was deleted. Try again later.';
	@override String get imageFailed => 'Docker stopped responding or reported an error while deleting, so it isn\'t clear whether the image is still there. The list has been refreshed.';
	@override String imageNamesGone({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Before that, the name ${names} was removed.',
		other: 'Before that, the names ${names} were removed.',
	);
	@override String get imageDeletedUnknownSize => 'The image was deleted. Docker doesn\'t say how much space that freed up.';
	@override String get imageDeletedNothingFreed => 'The image was deleted, but that freed up hardly any space: other images still use its data.';
	@override String imageDeleted({required Object size}) => 'The image was deleted. That freed up about ${size}, according to Docker.';
	@override String get dockerClearing => 'Clearing Docker leftovers…';
	@override String dockerFreed({required Object size}) => 'Freed up about ${size}, according to Docker.';
	@override String get dockerFailed => 'Docker stopped responding while clearing, so it isn\'t clear how much was cleared. Check in OrbStack, then measure again.';
	@override String confirmBody({required Object size, required Object place, required Object trash}) => 'About ${size} in ${place} will be deleted for good. It doesn\'t go to the ${trash}, and this can\'t be undone.';
	@override String get cancel => 'Cancel';
	@override String get confirmClear => 'Delete for good';
	@override String get checking => 'Checking whether anything is in use…';
	@override String inUse({required num n, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Nothing was cleared: ${programs} is using this. Close it, then try again.',
		other: 'Nothing was cleared: ${programs} are using this. Close them, then try again.',
	);
	@override String unnamedProgram({required Object pid}) => 'process ${pid}';
	@override String get gradleIdle => 'Gradle is running in the background and holds on to this, but it isn\'t building anything. It starts again by itself for the next build.';
	@override String get later => 'Later';
	@override String get stopGradle => 'Stop Gradle and clear cache';
	@override String get gradleBuilding => 'Gradle is building, so nothing was cleared. Wait until the build is done, then try again.';
	@override String get gradleStopping => 'Stopping Gradle…';
	@override String gradleStays({required num n, required Object helpers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${helpers} was asked to stop but is still running, so nothing was cleared. Try again in a few minutes.',
		other: '${helpers} were asked to stop but are still running, so nothing was cleared. Try again in a few minutes.',
	);
	@override String get checkFailed => 'Couldn\'t check whether an app is using this, so nothing was cleared.';
	@override String get unsafePath => 'The folder isn\'t what the app expected, so nothing was cleared.';
	@override String get unreadableNow => 'macOS didn\'t allow this folder to be read, so nothing was cleared.';
	@override Map<String, String> get holdsData => {
		'camoufox': 'This folder may also hold browser sessions that Camoucat Pro has saved (in pro/profiles), which can\'t be downloaded again, so nothing was cleared.',
	};
	@override String get askingNow => 'macOS is asking whether brainrot may read this folder. Answer its question, which may be behind another window, and the check goes on.';
	@override String get copiesBusy => 'Nothing was cleared: these copies are in use or were written a moment ago. Try again in a few minutes.';
	@override String clearing({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Clearing… ${count} item deleted, ${size}.',
		other: 'Clearing… ${count} items deleted, ${size}.',
	);
	@override String get stop => 'Stop';
	@override String get close => 'Close';
	@override String freed({required Object size}) => 'Freed up ${size}, measured by how much the free space grew.';
	@override String clearedWithoutDf({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Done: ${count} item deleted, ${size}. How much the free space grew couldn\'t be measured this time.',
		other: 'Done: ${count} items deleted, ${size}. How much the free space grew couldn\'t be measured this time.',
	);
	@override String stoppedAfter({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Stopped after ${count} item, ${size}; the rest is still there.',
		other: 'Stopped after ${count} items, ${size}; the rest is still there.',
	);
	@override String get stoppedBeforeAny => 'Stopped. Nothing was deleted.';
	@override String leftBehind({required num n, required Object count, required Object reasons}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} item couldn\'t be deleted: ${reasons}.',
		other: '${count} items couldn\'t be deleted: ${reasons}.',
	);
	@override late final _Translations$volume$leftReason$en leftReason = _Translations$volume$leftReason$en._(_root);
	@override String skippedInUse({required num n, required Object count, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} package was kept because it is in use by ${programs}.',
		other: '${count} packages were kept because they are in use by ${programs}.',
	);
	@override String copiesKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} copy was kept because it is in use or was written a moment ago.',
		other: '${count} copies were kept because they are in use or were written a moment ago.',
	);
	@override String get versionsBusy => 'Nothing was cleared: these old versions are running or were written a moment ago. Close the Claude Code sessions that use them, then try again.';
	@override String versionsKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${count} version was kept because it is running or was written a moment ago.',
		other: '${count} versions were kept because they are running or were written a moment ago.',
	);
	@override String get currentUnknown => 'Couldn\'t tell which version the claude command starts, so nothing was cleared.';
	@override String largeFolders({required Object size}) => 'Folders of ${size} or more';
	@override String moreFolders({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Show ${count} more folder, ${size}',
		other: 'Show ${count} more folders, ${size}',
	);
	@override String appleIntelligenceAdvice({required Object systemSettings, required Object pane, required Object writingTools}) => 'Not using Apple Intelligence? Turn it off in ${systemSettings} › ${pane}. Features that need it, such as “${writingTools}” and Image Playground, will then stop working.';
	@override String get appleIntelligenceUnmeasured => 'macOS doesn\'t let brainrot look into these folders, so it can\'t tell how much the models of Apple Intelligence take up. While Apple Intelligence is on, that is usually several gigabytes; once it is off, macOS removes them by itself when it needs the space.';
	@override String get appleIntelligenceHide => 'Hide this note';
	@override String get appleIntelligenceHideLabel => 'Hide the note about Apple Intelligence';
	@override String get appleIntelligenceHidden => 'The note about Apple Intelligence is hidden.';
	@override String get appleIntelligenceShow => 'Show again';
	@override String get appleIntelligenceShowLabel => 'Show the note about Apple Intelligence again';
	@override String get unreadableFolder => 'brainrot couldn\'t read this folder, so its size is unknown.';
	@override String unityRow({required Object name}) => 'Library of Unity project ${name}';
	@override String get unityOffer => 'Have Unity projects? Choose the folders they are in to clear the Library folder of each project.';
	@override String get chooseFolder => 'Choose folder…';
	@override String unityFolders({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Looking for Unity projects in these folders, up to ${count} folder down:',
		other: 'Looking for Unity projects in these folders, up to ${count} folders down:',
	);
	@override String get addFolder => 'Add folder…';
	@override String get removeFolder => 'Remove';
	@override String removeFolderLabel({required Object folder}) => 'Remove ${folder} from the folders searched for Unity projects';
	@override String unityNoneFound({required Object size}) => 'No Unity project with a Library folder of ${size} or more was found.';
	@override late final _Translations$volume$folderTrouble$en folderTrouble = _Translations$volume$folderTrouble$en._(_root);
	@override late final _Translations$volume$folderRefused$en folderRefused = _Translations$volume$folderRefused$en._(_root);
	@override String get folderChooserMessage => 'Choose a folder that holds Unity projects';
	@override String get folderChooserButton => 'Choose';
	@override String unityLocked({required Object time}) => 'Nothing was cleared: this project has a Temp/UnityLockfile, the sign that Unity has it open, and it isn\'t certain that a crash of Unity left it behind. Close Unity, then try again; if Unity has just crashed, try again in ${time}.';
}

// Path: ui.group
class _Translations$ui$group$en implements Translations$ui$group$vi {
	_Translations$ui$group$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get work => 'Work';
	@override String get distracting => 'Distracting';
	@override String get other => 'Other';
}

// Path: ui.focusType
class _Translations$ui$focusType$en implements Translations$ui$focusType$vi {
	_Translations$ui$focusType$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get work => 'Work';
	@override String get study => 'Study';
	@override String get creative => 'Creative';
	@override String get general => 'Focus';
	@override String get pomodoro => 'Pomodoro';
	@override String get deepWork => 'Deep work';
	@override String get meeting => 'Meeting';
	@override String get activeBreak => 'Break';
}

// Path: ui.achievement
class _Translations$ui$achievement$en implements Translations$ui$achievement$vi {
	_Translations$ui$achievement$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get focusStarter => 'A good start: 5 focus sessions.';
	@override String get focusMaster => 'Focus master: 10 sessions.';
	@override String get deepWorker => 'Deep work: 2 hours of focus today.';
	@override String get focusLegend => 'Legendary: 20 or more sessions in a row.';
}

// Path: background.sort
class _Translations$background$sort$en implements Translations$background$sort$vi {
	_Translations$background$sort$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get cpu => 'CPU';
	@override String get memory => 'Memory';
	@override String get background => 'Background';
}

// Path: background.heat
class _Translations$background$heat$en implements Translations$background$heat$vi {
	_Translations$background$heat$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get normal => 'normal';
	@override String get warm => 'warm';
	@override String get hot => 'hot';
	@override String get veryHot => 'very hot';
}

// Path: history.yesterday
class _Translations$history$yesterday$en implements Translations$history$yesterday$vi {
	_Translations$history$yesterday$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String workAndTotal({required Object work, required Object total}) => 'Yesterday you spent <work>${work}</work> on work, out of <total>${total}</total> on your Mac.';
	@override String noWorkButTotal({required Object total}) => 'Yesterday you spent <total>${total}</total> on your Mac, none of it on work.';
	@override String work({required Object work}) => 'Yesterday you spent <work>${work}</work> on work.';
	@override String get noWork => 'Yesterday you spent no time on work.';
	@override String total({required Object total}) => 'Yesterday you spent <total>${total}</total> on your Mac.';
}

// Path: history.thatDay
class _Translations$history$thatDay$en implements Translations$history$thatDay$vi {
	_Translations$history$thatDay$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String workAndTotal({required Object work, required Object total}) => 'That day you spent <work>${work}</work> on work, out of <total>${total}</total> on your Mac.';
	@override String noWorkButTotal({required Object total}) => 'That day you spent <total>${total}</total> on your Mac, none of it on work.';
	@override String work({required Object work}) => 'That day you spent <work>${work}</work> on work.';
	@override String get noWork => 'That day you spent no time on work.';
	@override String total({required Object total}) => 'That day you spent <total>${total}</total> on your Mac.';
}

// Path: volume.groupTitle
class _Translations$volume$groupTitle$en implements Translations$volume$groupTitle$vi {
	_Translations$volume$groupTitle$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get clearNow => 'Can be cleared now';
	@override String get reviewFirst => 'Check before deleting';
	@override String get advice => 'Only macOS can clear this';
}

// Path: volume.groupMeaning
class _Translations$volume$groupMeaning$en implements Translations$volume$groupMeaning$vi {
	_Translations$volume$groupMeaning$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get clearNow => 'Comes back by itself when needed; only the next build or download takes longer.';
	@override String get reviewFirst => 'Holds data, or things you would have to install again by hand; check first, then clean up in its own app.';
	@override String get advice => 'This app never deletes these files and doesn\'t count them in what can be cleared.';
}

// Path: volume.dockerPruneMeaning
class _Translations$volume$dockerPruneMeaning$en implements Translations$volume$dockerPruneMeaning$vi {
	_Translations$volume$dockerPruneMeaning$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String images({required Object button}) => '“${button}” only deletes unused images without a name.';
	@override String cache({required Object button}) => '“${button}” only deletes unused build cache.';
	@override String both({required Object button}) => '“${button}” only deletes unused images without a name and unused build cache.';
}

// Path: volume.dockerConfirmBody
class _Translations$volume$dockerConfirmBody$en implements Translations$volume$dockerConfirmBody$vi {
	_Translations$volume$dockerConfirmBody$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String images({required Object images}) => 'Unused images without a name (${images}) will be deleted for good. This can\'t be undone. A deleted image has to be built or pulled again. Containers, images with a name, and volumes stay as they are.';
	@override String cache({required Object cache}) => 'Unused build cache (${cache}) will be deleted for good. This can\'t be undone. Containers, images with a name, and volumes stay as they are.';
	@override String both({required Object images, required Object cache}) => 'Unused images without a name (${images}) and unused build cache (${cache}) will be deleted for good. This can\'t be undone. A deleted image has to be built or pulled again. Containers, images with a name, and volumes stay as they are.';
}

// Path: volume.leftReason
class _Translations$volume$leftReason$en implements Translations$volume$leftReason$vi {
	_Translations$volume$leftReason$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get permission => 'no permission';
	@override String get busy => 'in use';
	@override String get otherVolume => 'on another disk';
	@override String get unsafe => 'not as expected';
	@override String get unknown => 'another error';
}

// Path: volume.folderTrouble
class _Translations$volume$folderTrouble$en implements Translations$volume$folderTrouble$vi {
	_Translations$volume$folderTrouble$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get missing => 'this folder is no longer there';
	@override String get unreadable => 'macOS denied access';
	@override String get unsafe => 'no longer a real folder of yours';
}

// Path: volume.folderRefused
class _Translations$volume$folderRefused$en implements Translations$volume$folderRefused$vi {
	_Translations$volume$folderRefused$en._(this._root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get home => 'Not added: that is your home folder or a folder it is in. This app never searches the whole home folder; choose a folder that holds your projects.';
	@override String get outside => 'Not added: that folder is outside your home folder or on another disk. This app only clears inside the home folder.';
	@override String protected({required Object trash}) => 'Not added: that folder is in ~/Library or the ${trash}, which hold the data of your programs and are protected by macOS.';
	@override String get unusable => 'Not added: that isn\'t a real folder of yours.';
	@override String get unreadable => 'Not added: macOS didn\'t let brainrot read that folder. If macOS asks whether brainrot may access it, allow it, then choose the folder again.';
}
