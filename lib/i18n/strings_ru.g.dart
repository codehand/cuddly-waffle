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
class TranslationsRu with BaseTranslations<AppLocale, Translations> implements Translations {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsRu({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.ru,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <ru>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final TranslationsRu _root = this; // ignore: unused_field

	@override 
	TranslationsRu $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsRu(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$ui$ru ui = _Translations$ui$ru._(_root);
	@override late final _Translations$format$ru format = _Translations$format$ru._(_root);
	@override late final _Translations$macos$ru macos = _Translations$macos$ru._(_root);
	@override late final _Translations$background$ru background = _Translations$background$ru._(_root);
	@override late final _Translations$focus$ru focus = _Translations$focus$ru._(_root);
	@override late final _Translations$history$ru history = _Translations$history$ru._(_root);
	@override late final _Translations$input$ru input = _Translations$input$ru._(_root);
	@override late final _Translations$menuBar$ru menuBar = _Translations$menuBar$ru._(_root);
	@override late final _Translations$rules$ru rules = _Translations$rules$ru._(_root);
	@override late final _Translations$volume$ru volume = _Translations$volume$ru._(_root);
}

// Path: ui
class _Translations$ui$ru implements Translations$ui$vi {
	_Translations$ui$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get day => 'День';
	@override String get week => 'Неделя';
	@override String get month => 'Месяц';
	@override String get rules => 'Приложения и правила';
	@override String get focus => 'Фокус';
	@override String get zoomLabel => 'Вид';
	@override late final _Translations$ui$group$ru group = _Translations$ui$group$ru._(_root);
	@override late final _Translations$ui$focusType$ru focusType = _Translations$ui$focusType$ru._(_root);
	@override String get healthScore => 'Индекс здоровья';
	@override String get appsUsed => 'Приложения за день';
	@override String get wholeDay => 'Весь день';
	@override String get pickBlock => 'Нажмите отрезок на ленте, чтобы увидеть подробности.';
	@override String get changeGroup => 'Сменить группу';
	@override String get setLimit => 'Задать лимит';
	@override String get showLess => 'Свернуть';
	@override String showMore({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Ещё ${count} приложение, ${time}',
		few: 'Ещё ${count} приложения, ${time}',
		many: 'Ещё ${count} приложений, ${time}',
	);
	@override String moreApps({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'И ещё ${count} приложение, ${time}',
		few: 'И ещё ${count} приложения, ${time}',
		many: 'И ещё ${count} приложений, ${time}',
	);
	@override String changeGroupOf({required Object app, required Object group}) => 'Сменить группу: ${app}, сейчас «${group}»';
	@override String appTooltip({required Object app, required Object time, required Object group}) => '${app}: ${time}, ${group}';
	@override String daySentence({required Object total, required Object work}) => 'За Mac вы провели <total>${total}</total>, из них <work>${work}</work> — за работой.';
	@override String daySentenceWithoutWork({required Object total}) => 'За Mac вы провели <total>${total}</total>, но пока не работали.';
	@override String get emptyDaySentence => 'Сегодня ещё ничего не записано.';
	@override String get emptyDayBody => 'Лента будет заполняться, пока вы пользуетесь Mac.';
	@override String get permissionSentence => 'Время за Mac пока не записывается.';
	@override String get permissionTitle => 'Время за Mac не записывается';
	@override String permissionReason({required Object systemSettings, required Object privacyAndSecurity}) => 'macOS не разрешает этому приложению видеть, какое приложение у вас открыто. Чтобы включить запись, откройте «${systemSettings}», выберите «${privacyAndSecurity}», а затем:';
	@override String permissionStepDeviceControl({required Object deviceControl}) => 'В разделе «${deviceControl}» включите brainrot.';
	@override String permissionStepAutomation({required Object automation}) => 'В разделе «${automation}» разрешите brainrot управлять System Events.';
	@override String get away => 'Не за Mac';
	@override String span({required Object start, required Object end}) => '${start}–${end}';
	@override String block({required Object group, required Object span}) => '${group}: ${span}';
	@override String session({required Object type, required Object span}) => 'Сеанс «${type}»: ${span}';
	@override String sessionWithScore({required Object type, required Object span, required Object score}) => 'Сеанс «${type}»: ${span}, оценка ${score}';
	@override String plannedSession({required Object type, required Object span}) => 'План «${type}»: ${span}';
	@override String stripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Лента дня, ${count} отрезок',
		few: 'Лента дня, ${count} отрезка',
		many: 'Лента дня, ${count} отрезков',
	);
	@override String blockTitle({required Object group, required Object time}) => '${group}, ${time}';
	@override String blockTimes({required Object span, required Object time}) => '${span}, за Mac ${time}.';
	@override String blockSession({required Object type}) => 'Был сеанс «${type}».';
	@override String blockSessionWithScore({required Object type, required Object score}) => 'Был сеанс «${type}», оценка ${score}.';
	@override String get understood => 'Понятно';
	@override String get newAchievement => 'Новое достижение';
	@override String timeInApp({required Object time, required Object app}) => '${time} в ${app}';
	@override String focusStreak({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Сегодня ${count} сеанс фокуса подряд.',
		few: 'Сегодня ${count} сеанса фокуса подряд.',
		many: 'Сегодня ${count} сеансов фокуса подряд.',
	);
	@override late final _Translations$ui$achievement$ru achievement = _Translations$ui$achievement$ru._(_root);
	@override Map<String, String> get reminderMessage => {
		'subtle_time_check': 'Продолжить или остановиться здесь?',
		'subtle_breath': 'Сделайте паузу и глубоко вдохните.',
		'gentle_focus_reminder': 'Зачем вы открыли это приложение?',
		'gentle_time_awareness': 'Продолжить или немного отдохнуть?',
		'mindful_intention': 'Прежде чем продолжить, подумайте: чего вы хотите добиться?',
		'mindful_check_in': 'Как вы себя чувствуете? Это занятие вам помогает?',
		'reflective_purpose': 'Что нужно закончить сегодня, чтобы день удался?',
		'reflective_values': 'Вы действительно хотите тратить время именно на это?',
	};
	@override Map<String, List<String>> get reminderSuggestions => {
		'gentle_focus_reminder': [
			'Только взглянуть',
			'5 минут',
			'Одно конкретное дело',
		],
		'gentle_time_awareness': [
			'Ещё 10 минут',
			'Немного отдохнуть',
			'Заняться другим',
		],
		'mindful_intention': [
			'Узнать что-то новое',
			'Поговорить с кем-нибудь',
			'Немного развлечься',
			'Найти конкретную информацию',
		],
		'mindful_check_in': [
			'Всё хорошо, продолжаю',
			'Пора отдохнуть',
			'Заняться чем-то более полезным',
		],
		'reflective_purpose': [
			'Заняться своим делом',
			'Позвонить другу',
			'Узнать что-то новое',
			'Позаботиться о себе',
		],
		'reflective_values': [
			'Да, это важно',
			'Возможно, но буду следить за временем',
			'Нет, займусь другим',
		],
	};
}

// Path: format
class _Translations$format$ru implements Translations$format$vi {
	_Translations$format$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get underOneMinute => 'меньше минуты';
	@override String hours({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		other: '${count} ч',
	);
	@override String minutes({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		other: '${count} мин',
	);
	@override String seconds({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		other: '${count} с',
	);
	@override String hoursAndMinutes({required Object hours, required Object minutes}) => '${hours} ${minutes}';
	@override String minutesAndSeconds({required Object minutes, required Object seconds}) => '${minutes} ${seconds}';
	@override String get shortUnderOneMinute => '<1м';
	@override String shortMinutes({required Object minutes}) => '${minutes}м';
	@override String shortHours({required Object hours}) => '${hours}ч';
	@override String shortHoursAndMinutes({required Object hours, required Object minutes}) => '${hours}ч ${minutes}м';
	@override String hourOfDay({required Object hour}) => '${hour}:00';
	@override String get datePattern => 'EEEE, d MMMM';
	@override String get datePatternWithYear => 'EEEE, d MMMM y \'г.\'';
	@override String get monthPattern => 'LLLL y \'г.\'';
	@override List<String> get shortWeekdays => [
		'пн',
		'вт',
		'ср',
		'чт',
		'пт',
		'сб',
		'вс',
	];
	@override String get listComma => ', ';
	@override String get listAnd => ' и ';
	@override String get sentenceSpace => ' ';
	@override String gigabytes({required Object number}) => '${number} ГБ';
	@override String megabytes({required Object number}) => '${number} МБ';
	@override String kilobytes({required Object number}) => '${number} КБ';
	@override String bytes({required Object number}) => '${number} Б';
	@override String celsius({required Object degrees}) => '${degrees} °C';
}

// Path: macos
class _Translations$macos$ru implements Translations$macos$vi {
	_Translations$macos$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get systemSettings => 'Системные настройки';
	@override String get privacyAndSecurity => 'Конфиденциальность и безопасность';
	@override String get deviceControl => 'Управление устройством и доступ к данным';
	@override String get automation => 'Автоматизация';
	@override String get notifications => 'Уведомления';
	@override String get trash => 'Корзина';
	@override String get appleIntelligenceAndSiri => 'Apple Intelligence и Siri';
	@override String get writingTools => 'Инструменты для письма';
	@override String get fullDiskAccess => 'Полный доступ к диску';
}

// Path: background
class _Translations$background$ru implements Translations$background$vi {
	_Translations$background$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get place => 'В фоне';
	@override String headline({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		zero: 'В фоне нет работающих приложений.',
		one: 'В фоне работает <total>${count} приложение</total>.',
		few: 'В фоне работают <total>${count} приложения</total>.',
		many: 'В фоне работает <total>${count} приложений</total>.',
	);
	@override String get reading => 'Список приложений загружается.';
	@override String get unavailable => 'Не удалось узнать, какие приложения работают в фоне на этом Mac.';
	@override String get cpuMeaning => 'Время ЦП — это время, когда процессор действительно работал на приложение, в сумме по всем ядрам. Поэтому даже приложение, которым вы не пользуетесь, может набрать часы времени ЦП.';
	@override String sinceWhen({required Object time}) => 'Данные за сегодня считаются с ${time}, когда это приложение начало их собирать.';
	@override String macOSLeftOut({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Не учтён ${count} процесс самой macOS.',
		few: 'Не учтены ${count} процесса самой macOS.',
		many: 'Не учтено ${count} процессов самой macOS.',
	);
	@override String get approximateMeaning => 'Память со знаком ≈ указана приблизительно.';
	@override String get sortLabel => 'Сортировка';
	@override late final _Translations$background$sort$ru sort = _Translations$background$sort$ru._(_root);
	@override String get columnApp => 'Приложение';
	@override String get columnBackground => 'В фоне';
	@override String get columnCpu => 'ЦП сегодня';
	@override String get columnMemory => 'Память';
	@override String get notOpenedToday => 'Сегодня не открывалось';
	@override String get onlyHelpers => 'Только вспомогательные процессы';
	@override String get runsAsSystem => 'с правами системы';
	@override String get toolsRow => 'Другие инструменты и службы';
	@override String processCount({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} процесс',
		few: '${count} процесса',
		many: '${count} процессов',
	);
	@override String factBackground({required Object time}) => 'сегодня в фоне ${time}';
	@override String factCpu({required Object time}) => 'ЦП ${time}';
	@override String factMemory({required Object memory}) => 'память ${memory}';
	@override String dayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} приложение в фоне, ${app} ${memory}',
		few: '${count} приложения в фоне, ${app} ${memory}',
		many: '${count} приложений в фоне, ${app} ${memory}',
	);
	@override String pastDayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'В тот день ${count} приложение в фоне, ${app} ${memory}',
		few: 'В тот день ${count} приложения в фоне, ${app} ${memory}',
		many: 'В тот день ${count} приложений в фоне, ${app} ${memory}',
	);
	@override String get openPlace => 'Приложения в фоне и хранилище';
	@override String get processor => 'Процессор';
	@override String hottestToday({required Object temperature, required Object time}) => 'максимум за сегодня — ${temperature} в ${time}';
	@override String get temperature => 'Температура';
	@override late final _Translations$background$heat$ru heat = _Translations$background$heat$ru._(_root);
	@override String highestLevelToday({required Object level, required Object time}) => 'максимум за сегодня — ${level}, в ${time}';
	@override String get temperatureStrip => 'Температура процессора сегодня';
	@override String get levelStrip => 'Температура Mac сегодня';
	@override String hourValue({required Object hour, required Object value}) => '${hour}, ${value}';
	@override String hourRange({required Object hour, required Object low, required Object high}) => '${hour}, от ${low} до ${high}';
	@override String hourNotMeasured({required Object hour}) => '${hour}, нет измерений';
	@override String stripStep({required Object span, required Object value}) => '${span}, ${value}';
}

// Path: focus
class _Translations$focus$ru implements Translations$focus$vi {
	_Translations$focus$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get chooserEyebrow => 'Фокус';
	@override String get chooserHeadline => 'Начните сеанс фокуса.';
	@override String get sessionKindLabel => 'Вид сеанса';
	@override String get freeLength => 'Своё время';
	@override String get lengthLabel => 'Длительность';
	@override String get shorter => 'На 5 минут короче';
	@override String get longer => 'На 5 минут длиннее';
	@override String get distractingAppsTitle => 'Что считать отвлечением';
	@override String get modeChosen => 'Выбранные приложения';
	@override String get modeAllOthers => 'Все остальные';
	@override String get modeChosenHint => 'Отвлечением считаются выбранные приложения.';
	@override String get modeAllOthersHint => 'Отвлечением считаются все приложения, кроме выбранных.';
	@override String get noBlocking => 'Приложения не блокируются. Отвлекающее приложение только снижает оценку.';
	@override String get noAppsChosen => 'Приложения не выбраны, поэтому у сеанса не будет оценки.';
	@override String get noAppsToOffer => 'Выбирать пока не из чего: приложения ещё не записаны.';
	@override String get start => 'Начать';
	@override String get planForLater => 'Запланировать…';
	@override String kindWithLength({required Object type, required Object length}) => '${type} · ${length}';
	@override String startLabel({required Object type, required Object length}) => 'Начать: ${type}, ${length}';
	@override String sessionStripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Лента сеанса фокуса, ${count} отвлечение',
		few: 'Лента сеанса фокуса, ${count} отвлечения',
		many: 'Лента сеанса фокуса, ${count} отвлечений',
	);
	@override String appCounts({required Object app}) => '${app}, считается отвлечением';
	@override String appDoesNotCount({required Object app}) => '${app}, не считается отвлечением';
	@override String runningEyebrow({required Object type, required Object length}) => '${type}, ${length}';
	@override String get remaining => 'Осталось';
	@override String remainingInApp({required Object app}) => 'Осталось · Сейчас вы в <app>${app}</app>';
	@override String get pausedNow => 'Сеанс на паузе';
	@override String get pause => 'Пауза';
	@override String get resume => 'Продолжить';
	@override String get end => 'Завершить';
	@override String get noDistractionsYet => 'Отвлечений пока нет.';
	@override String get notTracked => 'В этом сеансе отвлечения не отслеживаются.';
	@override String distractionLine({required num n, required Object count, required Object time, required Object apps}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} отвлечение, всего ${time}: ${apps}',
		few: '${count} отвлечения, всего ${time}: ${apps}',
		many: '${count} отвлечений, всего ${time}: ${apps}',
	);
	@override String countsAsDistraction({required Object apps}) => 'Считается отвлечением: ${apps}';
	@override String allExceptAllowed({required Object apps}) => 'Считается отвлечением: всё, кроме ${apps}';
	@override String pausedFor({required Object time}) => 'Время на паузе: ${time}.';
	@override String machineSlept({required Object time}) => 'Mac спал ${time}; это время не считается.';
	@override String minuteAxis({required Object minutes}) => '${minutes} мин';
	@override String remainingLabel({required Object time}) => 'Осталось ${time}';
	@override String headerRunning({required Object clock}) => 'Фокус · ${clock}';
	@override String get headerPaused => 'На паузе';
	@override String headerRunningLabel({required Object time}) => 'Идёт сеанс фокуса, осталось ${time}. Открыть сеанс.';
	@override String get resultEyebrow => 'Сеанс завершён';
	@override String resultHeadline({required Object time}) => 'Вы были сосредоточены <work>${time}</work>.';
	@override String resultScore({required Object score}) => 'Оценка: ${score}';
	@override String get resultNoScore => 'Без оценки: отвлечения не отслеживались.';
	@override String get resultNoDistractions => 'Отвлечений не было.';
	@override String get endedEarly => 'Сеанс завершён досрочно.';
	@override String endedBySleep({required Object time}) => 'Mac спал слишком долго, поэтому сеанс завершён в ${time}.';
	@override String reachedTarget({required Object length}) => 'Цель достигнута: ${length}.';
	@override String get backToDay => 'К экрану «День»';
	@override String get newSession => 'Новый сеанс';
	@override String finishedTitle({required Object type}) => 'Сеанс «${type}» завершён';
	@override String finishedBody({required Object time}) => 'Вы были сосредоточены ${time}.';
	@override String finishedBodyWithScore({required Object time, required Object score}) => 'Вы были сосредоточены ${time}, оценка ${score}.';
	@override String stoppedTitle({required Object type}) => 'Сеанс «${type}» остановлен';
	@override String upcomingToday({required Object type, required Object time, required Object length}) => 'План: <type>${type}</type> в ${time}, ${length}';
	@override String upcomingTomorrow({required Object type, required Object time, required Object length}) => 'План: <type>${type}</type> завтра в ${time}, ${length}';
	@override String get today => 'Сегодня';
	@override String get tomorrow => 'Завтра';
	@override String get edit => 'Изменить';
	@override String get delete => 'Удалить';
	@override String get save => 'Сохранить';
	@override String get cancel => 'Отменить';
	@override String get planTitle => 'Запланировать сеанс фокуса';
	@override String get planTimeLabel => 'Начало';
	@override String get earlier15 => 'На 15 минут раньше';
	@override String get later15 => 'На 15 минут позже';
	@override String get timeFieldLabel => 'Время начала, например 16:00';
	@override String get timeInvalid => 'Такого времени нет.';
	@override String get timeInPast => 'Это время уже прошло.';
	@override String get planSaved => 'Сеанс запланирован.';
	@override String planToday({required Object type, required Object time, required Object length}) => '${type} в ${time}, ${length}';
	@override String planTomorrow({required Object type, required Object time, required Object length}) => '${type} завтра в ${time}, ${length}';
	@override String editOf({required Object plan}) => 'Изменить: ${plan}';
	@override String deleteOf({required Object plan}) => 'Удалить: ${plan}';
	@override String planDueTitle({required Object type}) => 'Пора начинать: ${type}';
	@override String get planDueBody => 'Откройте «Фокус», чтобы начать, или не делайте ничего, и план исчезнет сам.';
	@override String planDueBanner({required Object type, required Object time}) => 'Пора начинать: ${type} (${time}).';
	@override String startPlanned({required Object type}) => 'Начать: ${type}';
	@override String get skipPlanned => 'Пропустить';
}

// Path: history
class _Translations$history$ru implements Translations$history$vi {
	_Translations$history$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get previousDay => 'Предыдущий день';
	@override String get nextDay => 'Следующий день';
	@override String get today => 'Сегодня';
	@override String get previousMonth => 'Предыдущий месяц';
	@override String get nextMonth => 'Следующий месяц';
	@override String get thisMonth => 'Этот месяц';
	@override late final _Translations$history$yesterday$ru yesterday = _Translations$history$yesterday$ru._(_root);
	@override late final _Translations$history$thatDay$ru thatDay = _Translations$history$thatDay$ru._(_root);
	@override String get onlyScoreLeft => 'От этого дня остался только индекс здоровья.';
	@override String get nothingKnown => 'За этот день нет данных.';
	@override String get storedTitle => 'Что сохранилось';
	@override String storedReason({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Подробности по приложениям хранятся ${count} день. Потом остаются только итоги и индекс здоровья.',
		few: 'Подробности по приложениям хранятся ${count} дня. Потом остаются только итоги и индекс здоровья.',
		many: 'Подробности по приложениям хранятся ${count} дней. Потом остаются только итоги и индекс здоровья.',
	);
	@override String get workUnknown => 'Сколько вы работали в тот день, неизвестно.';
	@override String get screenTime => 'За Mac';
	@override String get lastSevenDays => 'Последние 7 дней';
	@override String get workColumn => 'Работа';
	@override String get scoreColumn => 'Индекс';
	@override String get noDetails => 'Остались только итоги';
	@override String get averageScore => 'Средний индекс';
	@override String weekRow({required Object weekday, required Object day}) => '${weekday}, ${day}';
	@override String weekPeak({required Object start, required Object end, required Object share}) => 'Больше всего вы работаете с <work>${start}:00 до ${end}:00</work>, это ${share} % работы за неделю.';
	@override String weekWork({required Object work}) => 'Вы работали <work>${work}</work>.';
	@override String get weekNoWork => 'Рабочего времени пока нет.';
	@override String get weekEmpty => 'Пока ничего не записано.';
	@override String monthWork({required num n, required Object work, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '<work>${work}</work> работы за ${count} день с данными.',
		few: '<work>${work}</work> работы за ${count} дня с данными.',
		many: '<work>${work}</work> работы за ${count} дней с данными.',
	);
	@override String monthWorkOfSomeDays({required num n, required Object work, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '<work>${work}</work> работы за ${count} день.',
		few: '<work>${work}</work> работы за ${count} дня.',
		many: '<work>${work}</work> работы за ${count} дней.',
	);
	@override String monthAverageScore({required Object score}) => 'Средний индекс здоровья — <total>${score}</total>.';
	@override String get thisMonthEmpty => 'В этом месяце ещё ничего не записано.';
	@override String get monthEmpty => 'За этот месяц нет данных.';
	@override String score({required Object score}) => 'Индекс ${score}';
	@override String olderDays({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Ленты хранятся ${count} день, потом остаются только рабочее время и индекс здоровья.',
		few: 'Ленты хранятся ${count} дня, потом остаются только рабочее время и индекс здоровья.',
		many: 'Ленты хранятся ${count} дней, потом остаются только рабочее время и индекс здоровья.',
	);
	@override String daysWithoutWorkTime({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Для ${count} дня рабочее время неизвестно.',
		few: 'Для ${count} дней рабочее время неизвестно.',
		many: 'Для ${count} дней рабочее время неизвестно.',
	);
	@override String get factNoWork => 'Без рабочего времени';
	@override String factWork({required Object time}) => 'Работа ${time}';
	@override String factTotal({required Object time}) => 'За Mac ${time}';
	@override String factScore({required Object score}) => 'Индекс здоровья ${score}';
	@override String get factNothing => 'Нет данных';
}

// Path: input
class _Translations$input$ru implements Translations$input$vi {
	_Translations$input$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String opens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Открыто ${count} раз',
		few: 'Открыто ${count} раза',
		many: 'Открыто ${count} раз',
	);
	@override String keyPresses({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} нажатие',
		few: '${count} нажатия',
		many: '${count} нажатий',
	);
	@override String mouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} клик',
		few: '${count} клика',
		many: '${count} кликов',
	);
	@override String typingTime({required Object time}) => 'клавиатура ${time}';
	@override String mouseTime({required Object time}) => 'мышь ${time}';
	@override String get noData => 'данных о клавишах и мыши нет';
	@override String appOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Приложения открывались ${count} раз',
		few: 'Приложения открывались ${count} раза',
		many: 'Приложения открывались ${count} раз',
	);
	@override String dayTimes({required Object typing, required Object mouse}) => 'Клавиатура ${typing} · мышь ${mouse}';
	@override String shortOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Открыто ${count} раз',
		few: 'Открыто ${count} раза',
		many: 'Открыто ${count} раз',
	);
	@override String shortMouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} клик',
		few: '${count} клика',
		many: '${count} кликов',
	);
	@override String shortTypingTime({required Object time}) => 'клавиатура ${time}';
	@override String shortMouseTime({required Object time}) => 'мышь ${time}';
	@override String asSentence({required Object facts}) => '${facts}.';
	@override String get privacyLabel => 'Клавиши и мышь';
	@override String get privacyValue => 'Только подсчёт';
	@override String get privacyMeaning => 'Приложение считает нажатия и клики, но никогда не записывает, какие клавиши вы нажимаете.';
}

// Path: menuBar
class _Translations$menuBar$ru implements Translations$menuBar$vi {
	_Translations$menuBar$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get open => 'Открыть brainrot';
	@override String get quit => 'Завершить brainrot';
	@override String get start25 => 'Фокус на 25 минут';
	@override String get openApp => 'Открыть';
	@override String working({required Object time}) => 'Работа: ${time}';
	@override String get nothingYet => 'Рабочего времени пока нет';
	@override String get pause => 'Пауза';
	@override String get resume => 'Продолжить';
	@override String get end => 'Завершить';
	@override String remaining({required Object clock}) => 'Осталось ${clock}';
	@override String pausedRemaining({required Object clock}) => 'Пауза, осталось ${clock}';
	@override String itemLabel({required Object time}) => 'brainrot, работа ${time}';
	@override String runningItemLabel({required Object type, required Object remaining}) => '${type}, ${remaining}';
	@override String get stripLabelEmpty => 'Лента за сегодня, данных пока нет';
	@override String stripLabel({required Object work, required Object total}) => 'Лента за сегодня: работа ${work}, за Mac ${total}';
	@override String get screenOff => 'Выключить экран';
	@override String screenOffIn({required Object time}) => 'Экран выключится через ${time}. Нажмите, чтобы отменить.';
	@override String get screenOffFailed => 'Не удалось выключить экран. Команда macOS не выполнена.';
	@override String limitNearTitle({required Object app}) => '${app}: время почти вышло';
	@override String limitNearBody({required Object time}) => 'До сегодняшнего лимита осталось ${time}.';
	@override String limitOverTitle({required Object app}) => '${app}: время вышло';
	@override String get limitReachedBody => 'Сегодняшний лимит исчерпан.';
	@override String limitOverBody({required Object time}) => 'Сегодняшний лимит превышен на ${time}.';
	@override String get notificationsOffTitle => 'Уведомления выключены';
	@override String notificationsOffBody({required Object systemSettings, required Object notifications}) => 'Чтобы получать напоминания, когда окно скрыто, включите уведомления: «${systemSettings}» › «${notifications}» › brainrot.';
}

// Path: rules
class _Translations$rules$ru implements Translations$rules$vi {
	_Translations$rules$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get title => 'Одна строка на приложение, всё настраивается здесь.';
	@override String get searchHint => 'Найти приложение';
	@override String get columnApp => 'Приложение';
	@override String get columnGroup => 'Группа';
	@override String get columnLimit => 'Лимит в день';
	@override String get columnReminder => 'Напомнить через';
	@override String get columnToday => 'Сегодня';
	@override String get none => 'Нет';
	@override String get emptyTable => 'Приложения ещё не записаны. Таблица будет заполняться, пока вы пользуетесь Mac.';
	@override String get noMatches => 'Подходящих приложений нет.';
	@override String showMoreApps({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Показать ещё ${count} приложение',
		few: 'Показать ещё ${count} приложения',
		many: 'Показать ещё ${count} приложений',
	);
	@override String groupOf({required Object app}) => 'Группа для ${app}';
	@override String limitOf({required Object app}) => 'Лимит в день для ${app}';
	@override String reminderOf({required Object app}) => 'Напоминание для ${app}';
	@override String cellLabel({required Object what, required Object value}) => '${what}: ${value}';
	@override String todayOf({required Object app, required Object time}) => '${app}, сегодня: ${time}';
	@override String get workHoursOnly => 'Только в рабочее время';
	@override String get workHoursMeaning => 'Напоминает с 9:00 до 17:00, с понедельника по пятницу.';
	@override String reminderAfter({required Object time}) => '${time}';
	@override String reminderInWorkHours({required Object time}) => '${time} · в рабочее время';
	@override String get tracking => 'Запись';
	@override String get trackingOn => 'Включена';
	@override String get trackingOff => 'На паузе';
	@override String get idleLabel => 'Считать, что вас нет, через';
	@override String get keepLabel => 'Данные хранятся';
	@override String keepValue({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} день',
		few: '${count} дня',
		many: '${count} дней',
	);
	@override String get keepMeaning => 'Более старые подробности удаляются, итоги и индекс здоровья остаются.';
	@override String get language => 'Язык';
	@override String get languageOfMac => 'Как на Mac';
	@override String get notifications => 'Уведомления';
	@override String get notificationsOn => 'Включены';
	@override String get notificationsOff => 'Выключены';
	@override String get notificationsNotAsked => 'Ещё не включены';
	@override String get notificationsMeaning => 'Чтобы получать напоминания, когда окно скрыто.';
	@override String get allowNotifications => 'Включить уведомления';
	@override String openSystemSettings({required Object systemSettings}) => 'Открыть «${systemSettings}»';
	@override String get deleteAll => 'Удалить все данные';
	@override String get deleteTitle => 'Удалить все данные?';
	@override String get deleteWhat => 'Будет удалено всё, что записано: время за Mac, число нажатий и кликов, данные о фоновых приложениях, индекс здоровья за каждый день, сеансы фокуса и планы, серии сеансов, закономерности использования, история напоминаний и предупреждений о лимитах. Восстановить удалённое будет нельзя.';
	@override String get deleteKept => 'Останется то, что вы задали: группы приложений, лимиты, напоминания и настройки.';
	@override String get deleteOldVersion => 'На этом Mac остались данные старой версии brainrot. Вместе с остальным они не удаляются. Чтобы удалить и их, удалите это в Finder:';
	@override String get delete => 'Удалить';
	@override String get cancel => 'Отменить';
}

// Path: volume
class _Translations$volume$ru implements Translations$volume$vi {
	_Translations$volume$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get tab => 'Хранилище';
	@override String get tabsLabel => 'Разделы страницы';
	@override String headline({required Object size}) => 'Можно очистить около <total>${size}</total>.';
	@override String get firstMeasuring => 'Измеряем, сколько можно очистить.';
	@override String get unavailable => 'На этом Mac не удаётся измерить занятое место.';
	@override String get approximateMeaning => 'Числа приблизительные: файлы с общими данными (жёсткие ссылки, клоны APFS) при удалении освобождают меньше места.';
	@override String measuredWhen({required Object time}) => 'Измерено в ${time}.';
	@override String get measuringNow => 'Измеряем…';
	@override String get remeasure => 'Измерить снова';
	@override String diskUsed({required Object size}) => 'Занято ${size}';
	@override String diskClearable({required Object size}) => 'Из них можно очистить ${size}';
	@override String diskFree({required Object size}) => 'Свободно ${size}';
	@override String diskBarLabel({required Object used, required Object clearable, required Object free}) => 'Диск: ${used}, ${clearable}, ${free}';
	@override late final _Translations$volume$groupTitle$ru groupTitle = _Translations$volume$groupTitle$ru._(_root);
	@override late final _Translations$volume$groupMeaning$ru groupMeaning = _Translations$volume$groupMeaning$ru._(_root);
	@override String get emptyGroup => 'Ничего существенного.';
	@override String showMore({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Показать ещё ${count} пункт, ${size}',
		few: 'Показать ещё ${count} пункта, ${size}',
		many: 'Показать ещё ${count} пунктов, ${size}',
	);
	@override String get showLess => 'Свернуть';
	@override String get clearButton => 'Очистить';
	@override String get openInFinder => 'Открыть в Finder';
	@override String clearButtonLabel({required Object name}) => 'Очистить ${name}';
	@override String clearQuestion({required Object name}) => 'Очистить ${name}?';
	@override String openInFinderLabel({required Object name}) => 'Открыть ${name} в Finder';
	@override String rowLabel({required Object name, required Object size}) => '${name}, ${size}';
	@override String get unreadable => 'macOS не даёт доступа';
	@override String unreadableMeaning({required Object button, required Object systemSettings, required Object privacyAndSecurity, required Object fullDiskAccess}) => 'macOS не даёт brainrot прочитать эту папку, потому что она принадлежит другой программе, поэтому неизвестно, сколько в ней занято. Если вы не разрешили доступ, когда macOS спрашивала, этот ответ действует, пока brainrot не завершит работу. Чтобы macOS спросила снова, завершите brainrot, откройте его снова и нажмите «${button}». В разделе «${systemSettings}» эту папку открывает только «${privacyAndSecurity}» › «${fullDiskAccess}», но вместе с ней и многое другое, а brainrot это не нужно.';
	@override String get asking => 'macOS ждёт ответа';
	@override String get askingMeaning => 'macOS спрашивает, можно ли brainrot получить доступ к данным других приложений, потому что эта папка принадлежит другой программе. Найдите этот вопрос, он может быть за другим окном. Пока вы не ответите, неизвестно, сколько в ней занято.';
	@override String get askingReason => 'brainrot заглядывает в кэш анализа фото в macOS, чтобы измерить оставшиеся там незавершённые копии, и удаляет их, только когда вы об этом попросите. Фото и документов в них нет.';
	@override Map<String, String> get entryName => {
		'go-build': 'Кэш сборки Go',
		'go-mod': 'Загруженные модули Go',
		'gradle': 'Кэш Gradle',
		'npm-cache': 'Кэш npm',
		'npx': 'Пакеты, запущенные через npx',
		'uv': 'Кэш uv',
		'bun': 'Кэш Bun',
		'updaters': 'Остатки обновлений',
		'homebrew': 'Кэш Homebrew',
		'goimports': 'Кэш goimports',
		'electron': 'Кэш Electron',
		'electron-builder': 'Кэш electron-builder',
		'pip': 'Кэш pip',
		'pnpm': 'Кэш pnpm',
		'xcode-derived': 'Кэш сборки Xcode',
		'claude-vm': 'Виртуальная машина приложения Claude',
		'android-avd': 'Эмуляторы Android',
		'codex-runtimes': 'Среды выполнения Codex',
		'codebase-memory': 'Индекс codebase-memory',
		'playwright': 'Браузеры Playwright',
		'photo-analysis': 'Незавершённые копии анализа фото в macOS',
		'simulators': 'Симуляторы iOS из Xcode',
		'docker': 'Docker',
		'chrome': 'Кэш Chrome',
		'puppeteer': 'Браузеры Puppeteer',
		'camoufox': 'Браузер Camoufox',
		'camoucat': 'Браузер Camoucat',
		'claude-code': 'Старые версии Claude Code',
		'unity-library': 'Папки Library проектов Unity',
		'tmp': 'Большие папки в /private/tmp',
		'apple-intelligence': 'Модели Apple Intelligence',
	};
	@override Map<String, String> get entryObject => {
		'go-build': 'кэш сборки Go',
		'go-mod': 'кэш модулей Go',
		'gradle': 'кэш Gradle',
		'npm-cache': 'кэш npm',
		'npx': 'кэш пакетов npx',
		'uv': 'кэш uv',
		'bun': 'кэш Bun',
		'updaters': 'остатки обновлений',
		'homebrew': 'кэш Homebrew',
		'goimports': 'кэш goimports',
		'electron': 'кэш Electron',
		'electron-builder': 'кэш electron-builder',
		'pip': 'кэш pip',
		'pnpm': 'кэш pnpm',
		'xcode-derived': 'кэш сборки Xcode',
		'claude-vm': 'виртуальную машину приложения Claude',
		'android-avd': 'эмуляторы Android',
		'codex-runtimes': 'среды выполнения Codex',
		'codebase-memory': 'индекс codebase-memory',
		'playwright': 'папку с браузерами Playwright',
		'photo-analysis': 'кэш анализа фото в macOS от незавершённых копий',
		'simulators': 'симуляторы iOS из Xcode',
		'docker': 'Docker',
		'chrome': 'кэш Chrome',
		'puppeteer': 'папку с браузерами Puppeteer',
		'camoufox': 'папку с браузером Camoufox',
		'camoucat': 'папку с браузером Camoucat',
		'claude-code': 'папку Claude Code от старых версий',
		'unity-library': 'папку Library проекта Unity',
		'tmp': 'большие папки в /private/tmp',
		'apple-intelligence': 'модели Apple Intelligence',
	};
	@override Map<String, String> get consequence => {
		'go-build': 'Go соберёт всё с нуля; следующая сборка займёт больше времени.',
		'go-mod': 'Go снова загрузит модули, когда они понадобятся; для закрытых модулей нужен доступ.',
		'gradle': 'Gradle снова загрузит и соберёт то, что понадобится.',
		'npm-cache': 'npm снова загрузит пакеты, когда они понадобятся.',
		'npx': 'npx снова загрузит пакеты при следующем запуске. Удаляются только те, из которых сейчас не запущен ни один процесс.',
		'uv': 'uv снова загрузит пакеты, когда они понадобятся.',
		'bun': 'Bun снова загрузит пакеты, когда они понадобятся.',
		'updaters': 'Приложения, которые ждут обновления, загрузят его снова.',
		'homebrew': 'Homebrew снова загрузит то, что понадобится.',
		'goimports': 'goimports заново создаст кэш при запуске.',
		'electron': 'Electron загрузится снова при сборке приложения.',
		'electron-builder': 'electron-builder снова загрузит то, что нужно для упаковки приложения.',
		'pip': 'pip снова загрузит пакеты, когда они понадобятся.',
		'pnpm': 'pnpm снова загрузит пакеты, когда они понадобятся.',
		'xcode-derived': 'Xcode соберёт всё с нуля.',
		'claude-vm': 'Это виртуальная машина, которой пользуется приложение Claude; без неё ему придётся загрузить всё с нуля. Освободите место в самом приложении Claude.',
		'android-avd': 'Это эмуляторы Android и данные в них. Ненужные удалите в Android Studio, в разделе Device Manager.',
		'codex-runtimes': 'Это среды выполнения, загруженные инструментами; при необходимости они загрузятся снова.',
		'codebase-memory': 'Это индекс исходного кода, созданный инструментом codebase-memory; без него инструменту придётся индексировать всё с нуля.',
		'playwright': 'Удалять безопасно, но перед следующим запуском тестов браузеры придётся загрузить снова командой «npx playwright install». Удаляются только браузеры и инструменты, которые загрузил сам Playwright; всё остальное в этой папке остаётся, например профили браузера Playwright MCP, в которых хранятся ваши входы в аккаунты.',
		'photo-analysis': 'Удаляются только незавершённые копии моделей, которые оставил анализ фото в macOS; фото и документов в них нет. Готовые модели остаются, как и копии, которые сейчас используются или только что записаны.',
		'simulators': 'Это симуляторы iOS и данные в них. Ненужные удалите в Xcode; команда «xcrun simctl delete unavailable» удаляет только те, которые ваша версия Xcode больше не поддерживает.',
		'docker': 'Если образ понадобится, его придётся собрать или загрузить снова.',
		'chrome': 'Chrome снова загрузит страницы и изображения, когда они понадобятся; поначалу страницы будут открываться чуть медленнее. Закладок, истории и паролей здесь нет. Перед очисткой закройте Chrome.',
		'puppeteer': 'Удалять безопасно, но перед следующим запуском браузеры придётся загрузить снова командой «npx puppeteer browsers install».',
		'camoufox': 'Удалять безопасно, но перед следующим запуском браузер придётся загрузить снова — командой «python3 -m camoufox fetch», если вы пользуетесь пакетом для Python, или «npx camoufox-js fetch», если пакетом npm camoufox-js. Camoufox теперь называется Camoucat. Новые пакеты camoucat по-прежнему используют эту папку, пока у них нет собственной; для них команда — «python3 -m camoucat fetch» или «npx camoucat fetch».',
		'camoucat': 'Удалять безопасно, но перед следующим запуском браузер придётся загрузить снова — командой «python3 -m camoucat fetch», если вы пользуетесь пакетом для Python, или «npx camoucat fetch», если пакетом npm.',
		'claude-code': 'Удаляются только версии Claude Code, которые больше не используются. Версия, которую запускает команда claude, остаётся, как и версии, которые сейчас запущены или только что записаны. Самому Claude Code старые версии не нужны; чтобы вернуться к одной из них, её придётся установить заново.',
		'unity-library': 'Unity создаст папку Library заново, когда вы в следующий раз откроете проект; это открытие будет долгим, потому что Unity придётся заново всё импортировать и скомпилировать. Удаляется только содержимое Library; Assets, Packages, ProjectSettings, UserSettings, Build и всё остальное в проекте остаётся как есть.',
		'tmp': 'Это папки, которые программы и скрипты оставили в /private/tmp. Приложение их не удаляет — оно не может знать, нужны ли они ещё какому-нибудь скрипту. Посмотрите их в Finder и удалите те, которые вам точно больше не нужны. macOS и сама удаляет там файлы, которые никто не читал и не изменял больше трёх дней.',
		'apple-intelligence': 'macOS сама удаляет эти модели, когда ей нужно место, поэтому после выключения это число какое-то время может не меняться.',
	};
	@override String get dockerPlace => 'В виртуальной машине OrbStack';
	@override String dockerSummary({required Object images, required Object cache}) => 'Неиспользуемые образы ${images} · кэш сборки ${cache}';
	@override String dockerVolumes({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${count} том сейчас без контейнера, занято ${size}. Это приложение не удаляет тома: в них могут быть настоящие данные, например база данных проекта. Удалить их можно только в OrbStack или командой docker.',
		few: '${count} тома сейчас без контейнера, занято ${size}. Это приложение не удаляет тома: в них могут быть настоящие данные, например база данных проекта. Удалить их можно только в OrbStack или командой docker.',
		many: '${count} томов сейчас без контейнера, занято ${size}. Это приложение не удаляет тома: в них могут быть настоящие данные, например база данных проекта. Удалить их можно только в OrbStack или командой docker.',
	);
	@override String dockerPruneButton({required Object size}) => 'Очистить ${size}';
	@override String dockerPruneButtonLabel({required Object size}) => 'Очистить ${size} лишнего в Docker';
	@override String get dockerPruneLabel => 'Удалить лишнее в Docker';
	@override String get dockerPruneQuestion => 'Удалить лишнее в Docker?';
	@override late final _Translations$volume$dockerPruneMeaning$ru dockerPruneMeaning = _Translations$volume$dockerPruneMeaning$ru._(_root);
	@override late final _Translations$volume$dockerConfirmBody$ru dockerConfirmBody = _Translations$volume$dockerConfirmBody$ru._(_root);
	@override String get images => 'Образы с именем, которые не использует ни один контейнер';
	@override String get deleteImage => 'Удалить';
	@override String deleteImageLabel({required Object image}) => 'Удалить образ ${image}';
	@override String get imageWithoutTag => 'без тега';
	@override String imageOtherNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'ещё ${count} имя',
		few: 'ещё ${count} имени',
		many: 'ещё ${count} имён',
	);
	@override String get createdUnknown => 'дата создания неизвестна';
	@override String get createdToday => 'создан сегодня';
	@override String get createdYesterday => 'создан вчера';
	@override String createdDaysAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'создан ${count} день назад',
		few: 'создан ${count} дня назад',
		many: 'создан ${count} дней назад',
	);
	@override String createdMonthsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'создан ${count} месяц назад',
		few: 'создан ${count} месяца назад',
		many: 'создан ${count} месяцев назад',
	);
	@override String createdYearsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'создан больше ${count} года назад',
		few: 'создан больше ${count} лет назад',
		many: 'создан больше ${count} лет назад',
	);
	@override String moreImages({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Показать ещё ${count} образ, ${size}',
		few: 'Показать ещё ${count} образа, ${size}',
		many: 'Показать ещё ${count} образов, ${size}',
	);
	@override String smallImages({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Ещё ${count} образа нет в списке: удаление почти не освободит места, потому что данные общие с другими образами или их очень мало.',
		few: 'Ещё ${count} образов нет в списке: удаление по одному почти не освободит места, потому что их данные общие с другими образами или они очень маленькие.',
		many: 'Ещё ${count} образов нет в списке: удаление по одному почти не освободит места, потому что их данные общие с другими образами или они очень маленькие.',
	);
	@override String get imageDialogTitle => 'Удаление образа';
	@override String get imageDialogQuestion => 'Удалить этот образ?';
	@override String imageHasNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Это ${count} имя одного и того же образа, все они исчезнут вместе с ним.',
		few: 'Это ${count} имени одного и того же образа, они исчезнут вместе с ним.',
		many: 'Это ${count} имён одного и того же образа, они исчезнут вместе с ним.',
	);
	@override String imageConfirmBody({required Object size}) => 'Около ${size}, которые занимает только этот образ, будут удалены навсегда. Отменить это нельзя. Если образ понадобится, его придётся загрузить снова; образ, собранный на этом Mac и никуда не отправленный, придётся собрать заново.';
	@override String get imageChecking => 'Проверяем, не используется ли этот образ каким-нибудь контейнером…';
	@override String get imageDeleting => 'Удаляем образ…';
	@override String imageInUse({required num n, required Object containers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Образ не удалён: его использует контейнер ${containers}.',
		few: 'Образ не удалён: его используют контейнеры ${containers}.',
		many: 'Образ не удалён: его используют контейнеры ${containers}.',
	);
	@override String get imageChanged => 'Образ изменился с тех пор, как был задан вопрос, поэтому удаление остановлено. Список обновлён.';
	@override String get imageRefused => 'Docker не даёт удалить этот образ; возможно, он нужен другому образу или контейнеру.';
	@override String get imageSilent => 'Docker не отвечает, поэтому ничего не удалено. Попробуйте позже.';
	@override String get imageFailed => 'Во время удаления Docker перестал отвечать или сообщил об ошибке, поэтому неясно, остался ли образ. Список обновлён.';
	@override String imageNamesGone({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'До этого имя ${names} уже было удалено.',
		few: 'До этого имена ${names} уже были удалены.',
		many: 'До этого имена ${names} уже были удалены.',
	);
	@override String get imageDeletedUnknownSize => 'Образ удалён. Docker не сообщил, сколько места освободилось.';
	@override String get imageDeletedNothingFreed => 'Образ удалён, но места почти не прибавилось: его данные нужны другим образам.';
	@override String imageDeleted({required Object size}) => 'Образ удалён. По данным Docker, освободилось около ${size}.';
	@override String get dockerClearing => 'Идёт очистка в Docker…';
	@override String dockerFreed({required Object size}) => 'По данным Docker, освободилось около ${size}.';
	@override String get dockerFailed => 'Во время очистки Docker перестал отвечать, поэтому неясно, сколько очищено. Проверьте в OrbStack и измерьте снова.';
	@override String confirmBody({required Object size, required Object place, required Object trash}) => 'Около ${size} в ${place} будут удалены навсегда. В папку «${trash}» они не попадут, и отменить это нельзя.';
	@override String get cancel => 'Отменить';
	@override String get confirmClear => 'Удалить навсегда';
	@override String get checking => 'Проверяем, не используется ли здесь что-нибудь…';
	@override String inUse({required num n, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Ничего не очищено: эти файлы использует ${programs}. Закройте программу и попробуйте снова.',
		few: 'Ничего не очищено: эти файлы используют ${programs}. Закройте эти программы и попробуйте снова.',
		many: 'Ничего не очищено: эти файлы используют ${programs}. Закройте эти программы и попробуйте снова.',
	);
	@override String unnamedProgram({required Object pid}) => 'процесс ${pid}';
	@override String get gradleIdle => 'Gradle работает в фоне и удерживает эти файлы, но ничего не собирает. При следующей сборке Gradle запустится сам.';
	@override String get later => 'Позже';
	@override String get stopGradle => 'Остановить Gradle и очистить кэш';
	@override String get gradleBuilding => 'Gradle сейчас собирает проект, поэтому ничего не очищено. Дождитесь конца сборки и попробуйте снова.';
	@override String get gradleStopping => 'Останавливаем Gradle…';
	@override String gradleStays({required num n, required Object helpers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: '${helpers} всё ещё работает, несмотря на команду остановиться, поэтому ничего не очищено. Попробуйте снова через несколько минут.',
		few: '${helpers} всё ещё работают, несмотря на команду остановиться, поэтому ничего не очищено. Попробуйте снова через несколько минут.',
		many: '${helpers} всё ещё работают, несмотря на команду остановиться, поэтому ничего не очищено. Попробуйте снова через несколько минут.',
	);
	@override String get checkFailed => 'Не удалось проверить, использует ли какое-нибудь приложение эти файлы, поэтому ничего не очищено.';
	@override String get unsafePath => 'Папка не такая, как ожидалось, поэтому ничего не очищено.';
	@override String get unreadableNow => 'macOS не даёт прочитать эту папку, поэтому ничего не очищено.';
	@override Map<String, String> get holdsData => {
		'camoufox': 'В этой папке могут лежать сеансы браузера, сохранённые Camoucat Pro (в pro/profiles), а загрузить их заново нельзя, поэтому ничего не очищено.',
	};
	@override String get askingNow => 'macOS спрашивает, можно ли brainrot прочитать эту папку. Ответьте на этот вопрос, он может быть за другим окном, и проверка продолжится.';
	@override String get copiesBusy => 'Ничего не очищено: эти копии сейчас используются или только что записаны. Попробуйте снова через несколько минут.';
	@override String clearing({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Очищаем… удалён ${count} объект, ${size}.',
		few: 'Очищаем… удалено ${count} объекта, ${size}.',
		many: 'Очищаем… удалено ${count} объектов, ${size}.',
	);
	@override String get stop => 'Остановить';
	@override String get close => 'Закрыть';
	@override String freed({required Object size}) => 'Освобождено ${size} — на столько выросло свободное место.';
	@override String clearedWithoutDf({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Готово: удалён ${count} объект, ${size}. Насколько выросло свободное место, на этот раз измерить не удалось.',
		few: 'Готово: удалено ${count} объекта, ${size}. Насколько выросло свободное место, на этот раз измерить не удалось.',
		many: 'Готово: удалено ${count} объектов, ${size}. Насколько выросло свободное место, на этот раз измерить не удалось.',
	);
	@override String stoppedAfter({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Остановлено, удалён ${count} объект, ${size}; остальное на месте.',
		few: 'Остановлено, удалено ${count} объекта, ${size}; остальное на месте.',
		many: 'Остановлено, удалено ${count} объектов, ${size}; остальное на месте.',
	);
	@override String get stoppedBeforeAny => 'Остановлено. Ничего не удалено.';
	@override String leftBehind({required num n, required Object count, required Object reasons}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Не удалось удалить ${count} объект: ${reasons}.',
		few: 'Не удалось удалить ${count} объекта: ${reasons}.',
		many: 'Не удалось удалить ${count} объектов: ${reasons}.',
	);
	@override late final _Translations$volume$leftReason$ru leftReason = _Translations$volume$leftReason$ru._(_root);
	@override String skippedInUse({required num n, required Object count, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Оставлен ${count} пакет из-за работающих программ: ${programs}.',
		few: 'Оставлено ${count} пакета из-за работающих программ: ${programs}.',
		many: 'Оставлено ${count} пакетов из-за работающих программ: ${programs}.',
	);
	@override String copiesKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Оставлена ${count} копия: она используется или только что записана.',
		few: 'Оставлено ${count} копии: они используются или только что записаны.',
		many: 'Оставлено ${count} копий: они используются или только что записаны.',
	);
	@override String get versionsBusy => 'Ничего не очищено: эти старые версии сейчас запущены или только что записаны. Закройте сеансы Claude Code, которые в них работают, и попробуйте снова.';
	@override String versionsKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Оставлена ${count} версия: она запущена или только что записана.',
		few: 'Оставлено ${count} версии: они запущены или только что записаны.',
		many: 'Оставлено ${count} версий: они запущены или только что записаны.',
	);
	@override String get currentUnknown => 'Не удалось определить, какую версию запускает команда claude, поэтому ничего не очищено.';
	@override String largeFolders({required Object size}) => 'Папки от ${size}';
	@override String moreFolders({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Показать ещё ${count} папку, ${size}',
		few: 'Показать ещё ${count} папки, ${size}',
		many: 'Показать ещё ${count} папок, ${size}',
	);
	@override String appleIntelligenceAdvice({required Object systemSettings, required Object pane, required Object writingTools}) => 'Не пользуетесь Apple Intelligence? Его можно выключить в разделе «${systemSettings}» › «${pane}». После этого перестанут работать функции, которым он нужен, например «${writingTools}» и Image Playground.';
	@override String get appleIntelligenceUnmeasured => 'macOS не даёт brainrot заглянуть в эти папки, поэтому неизвестно, сколько занимают модели Apple Intelligence. Пока Apple Intelligence включён, это обычно несколько гигабайт; после выключения macOS сама удаляет их, когда ей нужно место.';
	@override String get appleIntelligenceHide => 'Скрыть эту заметку';
	@override String get appleIntelligenceHideLabel => 'Скрыть заметку об Apple Intelligence';
	@override String get appleIntelligenceHidden => 'Заметка об Apple Intelligence скрыта.';
	@override String get appleIntelligenceShow => 'Показать снова';
	@override String get appleIntelligenceShowLabel => 'Снова показать заметку об Apple Intelligence';
	@override String get unreadableFolder => 'brainrot не удалось прочитать эту папку, поэтому неизвестно, сколько в ней занято.';
	@override String unityRow({required Object name}) => 'Library проекта Unity ${name}';
	@override String get unityOffer => 'Есть проекты Unity? Выберите папки, в которых они лежат, чтобы очищать папку Library каждого проекта.';
	@override String get chooseFolder => 'Выбрать папку…';
	@override String unityFolders({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('ru'))(n,
		one: 'Проекты Unity ищутся в этих папках, не глубже ${count} вложенной папки:',
		few: 'Проекты Unity ищутся в этих папках, не глубже ${count} вложенных папок:',
		many: 'Проекты Unity ищутся в этих папках, не глубже ${count} вложенных папок:',
	);
	@override String get addFolder => 'Добавить папку…';
	@override String get removeFolder => 'Убрать';
	@override String removeFolderLabel({required Object folder}) => 'Убрать ${folder} из папок, где ищутся проекты Unity';
	@override String unityNoneFound({required Object size}) => 'Проектов Unity с папкой Library от ${size} не найдено.';
	@override late final _Translations$volume$folderTrouble$ru folderTrouble = _Translations$volume$folderTrouble$ru._(_root);
	@override late final _Translations$volume$folderRefused$ru folderRefused = _Translations$volume$folderRefused$ru._(_root);
	@override String get folderChooserMessage => 'Выберите папку, в которой лежат проекты Unity';
	@override String get folderChooserButton => 'Выбрать';
	@override String unityLocked({required Object time}) => 'Ничего не очищено: в этом проекте есть файл Temp/UnityLockfile — признак того, что проект открыт в Unity, — и нет уверенности, что он остался после сбоя Unity. Закройте Unity и попробуйте снова; если сбой Unity произошёл только что, попробуйте снова через ${time}.';
}

// Path: ui.group
class _Translations$ui$group$ru implements Translations$ui$group$vi {
	_Translations$ui$group$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get work => 'Работа';
	@override String get distracting => 'Отвлекающее';
	@override String get other => 'Другое';
}

// Path: ui.focusType
class _Translations$ui$focusType$ru implements Translations$ui$focusType$vi {
	_Translations$ui$focusType$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get work => 'Работа';
	@override String get study => 'Учёба';
	@override String get creative => 'Творчество';
	@override String get general => 'Фокус';
	@override String get pomodoro => 'Помодоро';
	@override String get deepWork => 'Глубокая работа';
	@override String get meeting => 'Встреча';
	@override String get activeBreak => 'Перерыв';
}

// Path: ui.achievement
class _Translations$ui$achievement$ru implements Translations$ui$achievement$vi {
	_Translations$ui$achievement$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get focusStarter => 'Хорошее начало: 5 сеансов фокуса.';
	@override String get focusMaster => 'Мастер фокуса: 10 сеансов.';
	@override String get deepWorker => 'Глубокая работа: сегодня 2 часа фокуса.';
	@override String get focusLegend => 'Легенда: 20 сеансов подряд или больше.';
}

// Path: background.sort
class _Translations$background$sort$ru implements Translations$background$sort$vi {
	_Translations$background$sort$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get cpu => 'ЦП';
	@override String get memory => 'Память';
	@override String get background => 'В фоне';
}

// Path: background.heat
class _Translations$background$heat$ru implements Translations$background$heat$vi {
	_Translations$background$heat$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get normal => 'нормальная';
	@override String get warm => 'повышенная';
	@override String get hot => 'высокая';
	@override String get veryHot => 'очень высокая';
}

// Path: history.yesterday
class _Translations$history$yesterday$ru implements Translations$history$yesterday$vi {
	_Translations$history$yesterday$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String workAndTotal({required Object total, required Object work}) => 'Вчера вы провели за Mac <total>${total}</total>, из них <work>${work}</work> — за работой.';
	@override String noWorkButTotal({required Object total}) => 'Вчера вы провели за Mac <total>${total}</total>, но не работали.';
	@override String work({required Object work}) => 'Вчера вы работали <work>${work}</work>.';
	@override String get noWork => 'Вчера вы не работали.';
	@override String total({required Object total}) => 'Вчера вы провели за Mac <total>${total}</total>.';
}

// Path: history.thatDay
class _Translations$history$thatDay$ru implements Translations$history$thatDay$vi {
	_Translations$history$thatDay$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String workAndTotal({required Object total, required Object work}) => 'В тот день вы провели за Mac <total>${total}</total>, из них <work>${work}</work> — за работой.';
	@override String noWorkButTotal({required Object total}) => 'В тот день вы провели за Mac <total>${total}</total>, но не работали.';
	@override String work({required Object work}) => 'В тот день вы работали <work>${work}</work>.';
	@override String get noWork => 'В тот день вы не работали.';
	@override String total({required Object total}) => 'В тот день вы провели за Mac <total>${total}</total>.';
}

// Path: volume.groupTitle
class _Translations$volume$groupTitle$ru implements Translations$volume$groupTitle$vi {
	_Translations$volume$groupTitle$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get clearNow => 'Можно очистить сразу';
	@override String get reviewFirst => 'Сначала посмотрите сами';
	@override String get advice => 'Очистить может только macOS';
}

// Path: volume.groupMeaning
class _Translations$volume$groupMeaning$ru implements Translations$volume$groupMeaning$vi {
	_Translations$volume$groupMeaning$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get clearNow => 'При необходимости всё это создастся снова само; только следующая сборка или загрузка будет дольше.';
	@override String get reviewFirst => 'Здесь данные или то, что придётся снова ставить вручную. Посмотрите, а лишнее удалите в приложении, которому оно принадлежит.';
	@override String get advice => 'Приложение никогда не удаляет эти файлы и не учитывает их в том, что можно очистить.';
}

// Path: volume.dockerPruneMeaning
class _Translations$volume$dockerPruneMeaning$ru implements Translations$volume$dockerPruneMeaning$vi {
	_Translations$volume$dockerPruneMeaning$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String images({required Object button}) => '«${button}» удаляет только образы без имени, которыми никто не пользуется.';
	@override String cache({required Object button}) => '«${button}» удаляет только неиспользуемый кэш сборки.';
	@override String both({required Object button}) => '«${button}» удаляет только образы без имени, которыми никто не пользуется, и неиспользуемый кэш сборки.';
}

// Path: volume.dockerConfirmBody
class _Translations$volume$dockerConfirmBody$ru implements Translations$volume$dockerConfirmBody$vi {
	_Translations$volume$dockerConfirmBody$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String images({required Object images}) => 'Образы без имени, которыми никто не пользуется (${images}), будут удалены навсегда. Отменить это нельзя. Если такой образ понадобится, его придётся собрать или загрузить снова. Контейнеры, образы с именем и тома останутся.';
	@override String cache({required Object cache}) => 'Неиспользуемый кэш сборки (${cache}) будет удалён навсегда. Отменить это нельзя. Контейнеры, образы с именем и тома останутся.';
	@override String both({required Object images, required Object cache}) => 'Образы без имени, которыми никто не пользуется (${images}), и неиспользуемый кэш сборки (${cache}) будут удалены навсегда. Отменить это нельзя. Если такой образ понадобится, его придётся собрать или загрузить снова. Контейнеры, образы с именем и тома останутся.';
}

// Path: volume.leftReason
class _Translations$volume$leftReason$ru implements Translations$volume$leftReason$vi {
	_Translations$volume$leftReason$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get permission => 'нет прав';
	@override String get busy => 'файл занят';
	@override String get otherVolume => 'на другом диске';
	@override String get unsafe => 'папка изменилась';
	@override String get unknown => 'другая ошибка';
}

// Path: volume.folderTrouble
class _Translations$volume$folderTrouble$ru implements Translations$volume$folderTrouble$vi {
	_Translations$volume$folderTrouble$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get missing => 'этой папки больше нет';
	@override String get unreadable => 'macOS не даёт доступа';
	@override String get unsafe => 'это больше не ваша настоящая папка';
}

// Path: volume.folderRefused
class _Translations$volume$folderRefused$ru implements Translations$volume$folderRefused$vi {
	_Translations$volume$folderRefused$ru._(this._root);

	final TranslationsRu _root; // ignore: unused_field

	// Translations
	@override String get home => 'Не добавлено: это ваша домашняя папка или папка, в которой она лежит. Приложение никогда не ищет по всей домашней папке; выберите папку, в которой лежат проекты.';
	@override String get outside => 'Не добавлено: эта папка находится вне вашей домашней папки или на другом диске. Приложение очищает только внутри домашней папки.';
	@override String protected({required Object trash}) => 'Не добавлено: эта папка находится в ~/Library или в папке «${trash}», где лежат данные программ и которые защищает macOS.';
	@override String get unusable => 'Не добавлено: это не настоящая папка, принадлежащая вам.';
	@override String get unreadable => 'Не добавлено: macOS не даёт brainrot прочитать эту папку. Если macOS спросит, можно ли brainrot получить к ней доступ, разрешите и выберите папку ещё раз.';
}
