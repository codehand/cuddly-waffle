///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef TranslationsVi = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.vi,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <vi>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final Translations$ui$vi ui = Translations$ui$vi._(_root);
	late final Translations$format$vi format = Translations$format$vi._(_root);
	late final Translations$macos$vi macos = Translations$macos$vi._(_root);
	late final Translations$background$vi background = Translations$background$vi._(_root);
	late final Translations$focus$vi focus = Translations$focus$vi._(_root);
	late final Translations$history$vi history = Translations$history$vi._(_root);
	late final Translations$input$vi input = Translations$input$vi._(_root);
	late final Translations$menuBar$vi menuBar = Translations$menuBar$vi._(_root);
	late final Translations$rules$vi rules = Translations$rules$vi._(_root);
	late final Translations$volume$vi volume = Translations$volume$vi._(_root);
}

// Path: ui
class Translations$ui$vi {
	Translations$ui$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Ngày'
	String get day => 'Ngày';

	/// vi: 'Tuần'
	String get week => 'Tuần';

	/// vi: 'Tháng'
	String get month => 'Tháng';

	/// vi: 'App và quy tắc'
	String get rules => 'App và quy tắc';

	/// vi: 'Tập trung'
	String get focus => 'Tập trung';

	/// vi: 'Mức xem'
	String get zoomLabel => 'Mức xem';

	late final Translations$ui$group$vi group = Translations$ui$group$vi._(_root);
	late final Translations$ui$focusType$vi focusType = Translations$ui$focusType$vi._(_root);

	/// vi: 'Điểm sức khoẻ'
	String get healthScore => 'Điểm sức khoẻ';

	/// vi: 'App đã dùng'
	String get appsUsed => 'App đã dùng';

	/// vi: 'Cả ngày'
	String get wholeDay => 'Cả ngày';

	/// vi: 'Bấm vào một đoạn trên dải để xem chi tiết.'
	String get pickBlock => 'Bấm vào một đoạn trên dải để xem chi tiết.';

	/// vi: 'Đổi nhóm'
	String get changeGroup => 'Đổi nhóm';

	/// vi: 'Đặt giới hạn'
	String get setLimit => 'Đặt giới hạn';

	/// vi: 'Thu gọn'
	String get showLess => 'Thu gọn';

	/// vi: '(other) {Xem thêm {count} app, {time}}'
	String showMore({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Xem thêm ${count} app, ${time}',
	);

	/// vi: '(other) {Và {count} app khác, {time}}'
	String moreApps({required num n, required Object count, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Và ${count} app khác, ${time}',
	);

	/// vi: 'Đổi nhóm của {app}, đang là {group}'
	String changeGroupOf({required Object app, required Object group}) => 'Đổi nhóm của ${app}, đang là ${group}';

	/// vi: '{app}: {time}, {group}'
	String appTooltip({required Object app, required Object time, required Object group}) => '${app}: ${time}, ${group}';

	/// vi: 'Bạn đã dành <work>{work}</work> cho công việc, trong <total>{total}</total> dùng máy.'
	String daySentence({required Object work, required Object total}) => 'Bạn đã dành <work>${work}</work> cho công việc, trong <total>${total}</total> dùng máy.';

	/// vi: 'Bạn chưa dành thời gian cho công việc, trong <total>{total}</total> dùng máy.'
	String daySentenceWithoutWork({required Object total}) => 'Bạn chưa dành thời gian cho công việc, trong <total>${total}</total> dùng máy.';

	/// vi: 'Hôm nay chưa có gì được ghi lại.'
	String get emptyDaySentence => 'Hôm nay chưa có gì được ghi lại.';

	/// vi: 'Dải ngày sẽ đầy dần khi bạn dùng máy.'
	String get emptyDayBody => 'Dải ngày sẽ đầy dần khi bạn dùng máy.';

	/// vi: 'Chưa ghi được thời gian dùng máy.'
	String get permissionSentence => 'Chưa ghi được thời gian dùng máy.';

	/// vi: 'Đang không ghi thời gian dùng máy'
	String get permissionTitle => 'Đang không ghi thời gian dùng máy';

	/// vi: 'macOS chưa cho phép app này xem bạn đang mở app nào. Để bật, mở {systemSettings}, chọn {privacyAndSecurity}, rồi:'
	String permissionReason({required Object systemSettings, required Object privacyAndSecurity}) => 'macOS chưa cho phép app này xem bạn đang mở app nào. Để bật, mở ${systemSettings}, chọn ${privacyAndSecurity}, rồi:';

	/// vi: 'Trong mục {deviceControl}, bật brainrot.'
	String permissionStepDeviceControl({required Object deviceControl}) => 'Trong mục ${deviceControl}, bật brainrot.';

	/// vi: 'Trong mục {automation}, cho brainrot điều khiển System Events.'
	String permissionStepAutomation({required Object automation}) => 'Trong mục ${automation}, cho brainrot điều khiển System Events.';

	/// vi: 'Rời máy'
	String get away => 'Rời máy';

	/// vi: '{start} đến {end}'
	String span({required Object start, required Object end}) => '${start} đến ${end}';

	/// vi: '{group}: {span}'
	String block({required Object group, required Object span}) => '${group}: ${span}';

	/// vi: 'Phiên {type}: {span}'
	String session({required Object type, required Object span}) => 'Phiên ${type}: ${span}';

	/// vi: 'Phiên {type}: {span}, {score} điểm'
	String sessionWithScore({required Object type, required Object span, required Object score}) => 'Phiên ${type}: ${span}, ${score} điểm';

	/// vi: 'Sắp tới, {type}: {span}'
	String plannedSession({required Object type, required Object span}) => 'Sắp tới, ${type}: ${span}';

	/// vi: '(other) {Dải ngày, {count} đoạn}'
	String stripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Dải ngày, ${count} đoạn',
	);

	/// vi: '{group}, {time}'
	String blockTitle({required Object group, required Object time}) => '${group}, ${time}';

	/// vi: '{span}, dùng máy {time}.'
	String blockTimes({required Object span, required Object time}) => '${span}, dùng máy ${time}.';

	/// vi: 'Có phiên {type}.'
	String blockSession({required Object type}) => 'Có phiên ${type}.';

	/// vi: 'Có phiên {type}, {score} điểm.'
	String blockSessionWithScore({required Object type, required Object score}) => 'Có phiên ${type}, ${score} điểm.';

	/// vi: 'Đã hiểu'
	String get understood => 'Đã hiểu';

	/// vi: 'Thành tích mới'
	String get newAchievement => 'Thành tích mới';

	/// vi: '{time} ở {app}'
	String timeInApp({required Object time, required Object app}) => '${time} ở ${app}';

	/// vi: '(other) {{count} phiên tập trung liên tiếp hôm nay.}'
	String focusStreak({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} phiên tập trung liên tiếp hôm nay.',
	);

	late final Translations$ui$achievement$vi achievement = Translations$ui$achievement$vi._(_root);
	Map<String, String> get reminderMessage => {
		'subtle_time_check': 'Dùng tiếp hay dừng ở đây?',
		'subtle_breath': 'Dừng lại và hít thở sâu một chút.',
		'gentle_focus_reminder': 'Bạn mở app này để làm việc gì?',
		'gentle_time_awareness': 'Dùng tiếp, hay nghỉ một chút?',
		'mindful_intention': 'Trước khi tiếp tục, bạn muốn đạt được điều gì?',
		'mindful_check_in': 'Bạn thấy thế nào? Việc này có đang giúp bạn không?',
		'reflective_purpose': 'Làm xong việc gì thì hôm nay bạn sẽ thấy hài lòng?',
		'reflective_values': 'Đây có phải là việc bạn thật sự muốn dành thời gian không?',
	};
	Map<String, List<String>> get reminderSuggestions => {
		'gentle_focus_reminder': [
			'Xem nhanh rồi thôi',
			'Dùng 5 phút',
			'Làm một việc cụ thể',
		],
		'gentle_time_awareness': [
			'Dùng thêm 10 phút',
			'Nghỉ một chút',
			'Chuyển sang việc khác',
		],
		'mindful_intention': [
			'Học một điều mới',
			'Trò chuyện với ai đó',
			'Giải trí một chút',
			'Tìm một thông tin cụ thể',
		],
		'mindful_check_in': [
			'Vẫn ổn, làm tiếp',
			'Đến lúc nghỉ',
			'Chuyển sang việc có ích hơn',
		],
		'reflective_purpose': [
			'Làm một việc của riêng mình',
			'Gọi cho một người bạn',
			'Học một điều mới',
			'Chăm sóc bản thân',
		],
		'reflective_values': [
			'Có, việc này quan trọng',
			'Có thể, nhưng nên để ý',
			'Không, làm việc khác',
		],
	};
}

// Path: format
class Translations$format$vi {
	Translations$format$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'dưới 1 phút'
	String get underOneMinute => 'dưới 1 phút';

	/// vi: '(other) {{count} giờ}'
	String hours({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} giờ',
	);

	/// vi: '(other) {{count} phút}'
	String minutes({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} phút',
	);

	/// vi: '(other) {{count} giây}'
	String seconds({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} giây',
	);

	/// vi: '{hours} {minutes}'
	String hoursAndMinutes({required Object hours, required Object minutes}) => '${hours} ${minutes}';

	/// vi: '{minutes} {seconds}'
	String minutesAndSeconds({required Object minutes, required Object seconds}) => '${minutes} ${seconds}';

	/// vi: '<1p'
	String get shortUnderOneMinute => '<1p';

	/// vi: '{minutes}p'
	String shortMinutes({required Object minutes}) => '${minutes}p';

	/// vi: '{hours}h00'
	String shortHours({required Object hours}) => '${hours}h00';

	/// vi: '{hours}h{minutes}'
	String shortHoursAndMinutes({required Object hours, required Object minutes}) => '${hours}h${minutes}';

	/// vi: '{hour}h'
	String hourOfDay({required Object hour}) => '${hour}h';

	/// vi: 'EEEE, d MMMM'
	String get datePattern => 'EEEE, d MMMM';

	/// vi: 'EEEE, d MMMM, y'
	String get datePatternWithYear => 'EEEE, d MMMM, y';

	/// vi: ''Tháng' M, y'
	String get monthPattern => '\'Tháng\' M, y';

	List<String> get shortWeekdays => [
		'T2',
		'T3',
		'T4',
		'T5',
		'T6',
		'T7',
		'CN',
	];

	/// vi: ', '
	String get listComma => ', ';

	/// vi: ' và '
	String get listAnd => ' và ';

	/// vi: ' '
	String get sentenceSpace => ' ';

	/// vi: '{number} GB'
	String gigabytes({required Object number}) => '${number} GB';

	/// vi: '{number} MB'
	String megabytes({required Object number}) => '${number} MB';

	/// vi: '{number} KB'
	String kilobytes({required Object number}) => '${number} KB';

	/// vi: '{number} B'
	String bytes({required Object number}) => '${number} B';

	/// vi: '{degrees} °C'
	String celsius({required Object degrees}) => '${degrees} °C';
}

// Path: macos
class Translations$macos$vi {
	Translations$macos$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Cài đặt hệ thống'
	String get systemSettings => 'Cài đặt hệ thống';

	/// vi: 'Quyền riêng tư & Bảo mật'
	String get privacyAndSecurity => 'Quyền riêng tư & Bảo mật';

	/// vi: 'Điều khiển thiết bị và truy cập dữ liệu'
	String get deviceControl => 'Điều khiển thiết bị và truy cập dữ liệu';

	/// vi: 'Tự động hóa'
	String get automation => 'Tự động hóa';

	/// vi: 'Thông báo'
	String get notifications => 'Thông báo';

	/// vi: 'Thùng rác'
	String get trash => 'Thùng rác';

	/// vi: 'Apple Intelligence & Siri'
	String get appleIntelligenceAndSiri => 'Apple Intelligence & Siri';

	/// vi: 'Công cụ viết'
	String get writingTools => 'Công cụ viết';

	/// vi: 'Quyền truy cập đầy đủ vào ổ đĩa'
	String get fullDiskAccess => 'Quyền truy cập đầy đủ vào ổ đĩa';
}

// Path: background
class Translations$background$vi {
	Translations$background$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Chạy ngầm'
	String get place => 'Chạy ngầm';

	/// vi: '(zero) {Không có app nào chạy ngầm.} (other) {Có <total>{count} app</total> đang chạy ngầm.}'
	String headline({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		zero: 'Không có app nào chạy ngầm.',
		other: 'Có <total>${count} app</total> đang chạy ngầm.',
	);

	/// vi: 'Đang đọc danh sách app.'
	String get reading => 'Đang đọc danh sách app.';

	/// vi: 'Không đọc được app chạy ngầm trên máy này.'
	String get unavailable => 'Không đọc được app chạy ngầm trên máy này.';

	/// vi: 'Thời gian CPU là thời gian bộ xử lý thật sự làm việc cho app, cộng từ mọi nhân, nên app để yên vẫn có thể tốn hàng giờ CPU.'
	String get cpuMeaning => 'Thời gian CPU là thời gian bộ xử lý thật sự làm việc cho app, cộng từ mọi nhân, nên app để yên vẫn có thể tốn hàng giờ CPU.';

	/// vi: 'Số hôm nay được đếm từ {time}, khi app này bắt đầu đo.'
	String sinceWhen({required Object time}) => 'Số hôm nay được đếm từ ${time}, khi app này bắt đầu đo.';

	/// vi: '(other) {Không tính {count} tiến trình của chính macOS.}'
	String macOSLeftOut({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Không tính ${count} tiến trình của chính macOS.',
	);

	/// vi: 'Bộ nhớ có dấu ≈ là số gần đúng.'
	String get approximateMeaning => 'Bộ nhớ có dấu ≈ là số gần đúng.';

	/// vi: 'Xếp theo'
	String get sortLabel => 'Xếp theo';

	late final Translations$background$sort$vi sort = Translations$background$sort$vi._(_root);

	/// vi: 'App'
	String get columnApp => 'App';

	/// vi: 'Chạy ngầm'
	String get columnBackground => 'Chạy ngầm';

	/// vi: 'CPU hôm nay'
	String get columnCpu => 'CPU hôm nay';

	/// vi: 'Bộ nhớ'
	String get columnMemory => 'Bộ nhớ';

	/// vi: 'Hôm nay chưa mở'
	String get notOpenedToday => 'Hôm nay chưa mở';

	/// vi: 'Chỉ có tiến trình phụ'
	String get onlyHelpers => 'Chỉ có tiến trình phụ';

	/// vi: 'quyền hệ thống'
	String get runsAsSystem => 'quyền hệ thống';

	/// vi: 'Công cụ và dịch vụ khác'
	String get toolsRow => 'Công cụ và dịch vụ khác';

	/// vi: '(other) {{count} tiến trình}'
	String processCount({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} tiến trình',
	);

	/// vi: 'chạy ngầm {time} hôm nay'
	String factBackground({required Object time}) => 'chạy ngầm ${time} hôm nay';

	/// vi: 'CPU {time}'
	String factCpu({required Object time}) => 'CPU ${time}';

	/// vi: 'bộ nhớ {memory}'
	String factMemory({required Object memory}) => 'bộ nhớ ${memory}';

	/// vi: '(other) {{count} app chạy ngầm, {app} {memory}}'
	String dayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} app chạy ngầm, ${app} ${memory}',
	);

	/// vi: '(other) {Hôm đó {count} app chạy ngầm, {app} {memory}}'
	String pastDayLine({required num n, required Object count, required Object app, required Object memory}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Hôm đó ${count} app chạy ngầm, ${app} ${memory}',
	);

	/// vi: 'App chạy ngầm và Volume'
	String get openPlace => 'App chạy ngầm và Volume';

	/// vi: 'Bộ xử lý'
	String get processor => 'Bộ xử lý';

	/// vi: 'cao nhất hôm nay {temperature} lúc {time}'
	String hottestToday({required Object temperature, required Object time}) => 'cao nhất hôm nay ${temperature} lúc ${time}';

	/// vi: 'Nhiệt độ'
	String get temperature => 'Nhiệt độ';

	late final Translations$background$heat$vi heat = Translations$background$heat$vi._(_root);

	/// vi: 'cao nhất hôm nay là {level}, lúc {time}'
	String highestLevelToday({required Object level, required Object time}) => 'cao nhất hôm nay là ${level}, lúc ${time}';

	/// vi: 'Nhiệt độ bộ xử lý hôm nay'
	String get temperatureStrip => 'Nhiệt độ bộ xử lý hôm nay';

	/// vi: 'Nhiệt độ của máy hôm nay'
	String get levelStrip => 'Nhiệt độ của máy hôm nay';

	/// vi: '{hour}, {value}'
	String hourValue({required Object hour, required Object value}) => '${hour}, ${value}';

	/// vi: '{hour}, từ {low} đến {high}'
	String hourRange({required Object hour, required Object low, required Object high}) => '${hour}, từ ${low} đến ${high}';

	/// vi: '{hour}, không đo'
	String hourNotMeasured({required Object hour}) => '${hour}, không đo';

	/// vi: '{span}, {value}'
	String stripStep({required Object span, required Object value}) => '${span}, ${value}';
}

// Path: focus
class Translations$focus$vi {
	Translations$focus$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Tập trung'
	String get chooserEyebrow => 'Tập trung';

	/// vi: 'Bắt đầu một phiên tập trung.'
	String get chooserHeadline => 'Bắt đầu một phiên tập trung.';

	/// vi: 'Kiểu phiên'
	String get sessionKindLabel => 'Kiểu phiên';

	/// vi: 'Tự chọn'
	String get freeLength => 'Tự chọn';

	/// vi: 'Độ dài'
	String get lengthLabel => 'Độ dài';

	/// vi: 'Ngắn hơn 5 phút'
	String get shorter => 'Ngắn hơn 5 phút';

	/// vi: 'Dài hơn 5 phút'
	String get longer => 'Dài hơn 5 phút';

	/// vi: 'Tính là xao nhãng'
	String get distractingAppsTitle => 'Tính là xao nhãng';

	/// vi: 'App đã chọn'
	String get modeChosen => 'App đã chọn';

	/// vi: 'Mọi app khác'
	String get modeAllOthers => 'Mọi app khác';

	/// vi: 'App được chọn sẽ tính là xao nhãng.'
	String get modeChosenHint => 'App được chọn sẽ tính là xao nhãng.';

	/// vi: 'Mọi app ngoài danh sách chọn sẽ tính là xao nhãng.'
	String get modeAllOthersHint => 'Mọi app ngoài danh sách chọn sẽ tính là xao nhãng.';

	/// vi: 'Không app nào bị chặn. Vào app xao nhãng chỉ làm giảm điểm.'
	String get noBlocking => 'Không app nào bị chặn. Vào app xao nhãng chỉ làm giảm điểm.';

	/// vi: 'Chưa chọn app nào, nên phiên sẽ không được chấm điểm.'
	String get noAppsChosen => 'Chưa chọn app nào, nên phiên sẽ không được chấm điểm.';

	/// vi: 'Chưa có app nào được ghi lại để chọn.'
	String get noAppsToOffer => 'Chưa có app nào được ghi lại để chọn.';

	/// vi: 'Bắt đầu'
	String get start => 'Bắt đầu';

	/// vi: 'Lên lịch…'
	String get planForLater => 'Lên lịch…';

	/// vi: '{type} · {length}'
	String kindWithLength({required Object type, required Object length}) => '${type} · ${length}';

	/// vi: 'Bắt đầu {type}, {length}'
	String startLabel({required Object type, required Object length}) => 'Bắt đầu ${type}, ${length}';

	/// vi: '(other) {Dải phiên tập trung, {count} lần xao nhãng}'
	String sessionStripLabel({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Dải phiên tập trung, ${count} lần xao nhãng',
	);

	/// vi: '{app}, tính là xao nhãng'
	String appCounts({required Object app}) => '${app}, tính là xao nhãng';

	/// vi: '{app}, không tính là xao nhãng'
	String appDoesNotCount({required Object app}) => '${app}, không tính là xao nhãng';

	/// vi: '{type}, {length}'
	String runningEyebrow({required Object type, required Object length}) => '${type}, ${length}';

	/// vi: 'còn lại.'
	String get remaining => 'còn lại.';

	/// vi: 'còn lại. Bạn đang ở <app>{app}</app>.'
	String remainingInApp({required Object app}) => 'còn lại. Bạn đang ở <app>${app}</app>.';

	/// vi: 'Đang tạm dừng.'
	String get pausedNow => 'Đang tạm dừng.';

	/// vi: 'Tạm dừng'
	String get pause => 'Tạm dừng';

	/// vi: 'Tiếp tục'
	String get resume => 'Tiếp tục';

	/// vi: 'Kết thúc'
	String get end => 'Kết thúc';

	/// vi: 'Chưa có lần xao nhãng nào.'
	String get noDistractionsYet => 'Chưa có lần xao nhãng nào.';

	/// vi: 'Không theo dõi xao nhãng trong phiên này.'
	String get notTracked => 'Không theo dõi xao nhãng trong phiên này.';

	/// vi: '(other) {{count} lần xao nhãng: {apps}, tổng {time}}'
	String distractionLine({required num n, required Object count, required Object apps, required Object time}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} lần xao nhãng: ${apps}, tổng ${time}',
	);

	/// vi: 'Tính là xao nhãng: {apps}'
	String countsAsDistraction({required Object apps}) => 'Tính là xao nhãng: ${apps}';

	/// vi: 'Tính là xao nhãng: mọi app ngoài {apps}'
	String allExceptAllowed({required Object apps}) => 'Tính là xao nhãng: mọi app ngoài ${apps}';

	/// vi: 'Đã tạm dừng {time}.'
	String pausedFor({required Object time}) => 'Đã tạm dừng ${time}.';

	/// vi: 'Máy đã ngủ {time}; thời gian này không tính.'
	String machineSlept({required Object time}) => 'Máy đã ngủ ${time}; thời gian này không tính.';

	/// vi: '{minutes} phút'
	String minuteAxis({required Object minutes}) => '${minutes} phút';

	/// vi: 'Còn lại {time}'
	String remainingLabel({required Object time}) => 'Còn lại ${time}';

	/// vi: 'Đang tập trung · {clock}'
	String headerRunning({required Object clock}) => 'Đang tập trung · ${clock}';

	/// vi: 'Đang tạm dừng'
	String get headerPaused => 'Đang tạm dừng';

	/// vi: 'Phiên tập trung đang chạy, còn {time}. Mở phiên.'
	String headerRunningLabel({required Object time}) => 'Phiên tập trung đang chạy, còn ${time}. Mở phiên.';

	/// vi: 'Phiên đã xong'
	String get resultEyebrow => 'Phiên đã xong';

	/// vi: 'Bạn đã tập trung <work>{time}</work>.'
	String resultHeadline({required Object time}) => 'Bạn đã tập trung <work>${time}</work>.';

	/// vi: 'Điểm: {score}'
	String resultScore({required Object score}) => 'Điểm: ${score}';

	/// vi: 'Không có điểm: xao nhãng không được theo dõi.'
	String get resultNoScore => 'Không có điểm: xao nhãng không được theo dõi.';

	/// vi: 'Không có lần xao nhãng nào.'
	String get resultNoDistractions => 'Không có lần xao nhãng nào.';

	/// vi: 'Phiên dừng trước mục tiêu.'
	String get endedEarly => 'Phiên dừng trước mục tiêu.';

	/// vi: 'Máy ngủ quá lâu nên phiên kết thúc lúc {time}.'
	String endedBySleep({required Object time}) => 'Máy ngủ quá lâu nên phiên kết thúc lúc ${time}.';

	/// vi: 'Đạt mục tiêu {length}.'
	String reachedTarget({required Object length}) => 'Đạt mục tiêu ${length}.';

	/// vi: 'Về màn hình Ngày'
	String get backToDay => 'Về màn hình Ngày';

	/// vi: 'Phiên mới'
	String get newSession => 'Phiên mới';

	/// vi: 'Xong phiên {type}'
	String finishedTitle({required Object type}) => 'Xong phiên ${type}';

	/// vi: 'Bạn đã tập trung {time}.'
	String finishedBody({required Object time}) => 'Bạn đã tập trung ${time}.';

	/// vi: 'Bạn đã tập trung {time}, {score} điểm.'
	String finishedBodyWithScore({required Object time, required Object score}) => 'Bạn đã tập trung ${time}, ${score} điểm.';

	/// vi: 'Phiên {type} đã dừng'
	String stoppedTitle({required Object type}) => 'Phiên ${type} đã dừng';

	/// vi: 'Sắp tới: <type>{type}</type> lúc {time}, {length}'
	String upcomingToday({required Object type, required Object time, required Object length}) => 'Sắp tới: <type>${type}</type> lúc ${time}, ${length}';

	/// vi: 'Sắp tới: <type>{type}</type> ngày mai lúc {time}, {length}'
	String upcomingTomorrow({required Object type, required Object time, required Object length}) => 'Sắp tới: <type>${type}</type> ngày mai lúc ${time}, ${length}';

	/// vi: 'Hôm nay'
	String get today => 'Hôm nay';

	/// vi: 'Ngày mai'
	String get tomorrow => 'Ngày mai';

	/// vi: 'Sửa'
	String get edit => 'Sửa';

	/// vi: 'Xoá'
	String get delete => 'Xoá';

	/// vi: 'Lưu'
	String get save => 'Lưu';

	/// vi: 'Huỷ'
	String get cancel => 'Huỷ';

	/// vi: 'Lên lịch phiên tập trung'
	String get planTitle => 'Lên lịch phiên tập trung';

	/// vi: 'Bắt đầu lúc'
	String get planTimeLabel => 'Bắt đầu lúc';

	/// vi: 'Sớm hơn 15 phút'
	String get earlier15 => 'Sớm hơn 15 phút';

	/// vi: 'Muộn hơn 15 phút'
	String get later15 => 'Muộn hơn 15 phút';

	/// vi: 'Giờ bắt đầu, ví dụ 16:00'
	String get timeFieldLabel => 'Giờ bắt đầu, ví dụ 16:00';

	/// vi: 'Giờ không hợp lệ.'
	String get timeInvalid => 'Giờ không hợp lệ.';

	/// vi: 'Giờ này đã qua.'
	String get timeInPast => 'Giờ này đã qua.';

	/// vi: 'Đã lên lịch.'
	String get planSaved => 'Đã lên lịch.';

	/// vi: '{type} lúc {time}, {length}'
	String planToday({required Object type, required Object time, required Object length}) => '${type} lúc ${time}, ${length}';

	/// vi: '{type} ngày mai lúc {time}, {length}'
	String planTomorrow({required Object type, required Object time, required Object length}) => '${type} ngày mai lúc ${time}, ${length}';

	/// vi: 'Sửa {plan}'
	String editOf({required Object plan}) => 'Sửa ${plan}';

	/// vi: 'Xoá {plan}'
	String deleteOf({required Object plan}) => 'Xoá ${plan}';

	/// vi: 'Đến giờ {type}'
	String planDueTitle({required Object type}) => 'Đến giờ ${type}';

	/// vi: 'Mở Tập trung để bắt đầu, hoặc để lịch này tự biến mất.'
	String get planDueBody => 'Mở Tập trung để bắt đầu, hoặc để lịch này tự biến mất.';

	/// vi: 'Đến giờ {type} ({time}).'
	String planDueBanner({required Object type, required Object time}) => 'Đến giờ ${type} (${time}).';

	/// vi: 'Bắt đầu {type}'
	String startPlanned({required Object type}) => 'Bắt đầu ${type}';

	/// vi: 'Bỏ qua'
	String get skipPlanned => 'Bỏ qua';
}

// Path: history
class Translations$history$vi {
	Translations$history$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Ngày trước'
	String get previousDay => 'Ngày trước';

	/// vi: 'Ngày sau'
	String get nextDay => 'Ngày sau';

	/// vi: 'Hôm nay'
	String get today => 'Hôm nay';

	/// vi: 'Tháng trước'
	String get previousMonth => 'Tháng trước';

	/// vi: 'Tháng sau'
	String get nextMonth => 'Tháng sau';

	/// vi: 'Tháng này'
	String get thisMonth => 'Tháng này';

	late final Translations$history$yesterday$vi yesterday = Translations$history$yesterday$vi._(_root);
	late final Translations$history$thatDay$vi thatDay = Translations$history$thatDay$vi._(_root);

	/// vi: 'Ngày này chỉ còn điểm sức khoẻ.'
	String get onlyScoreLeft => 'Ngày này chỉ còn điểm sức khoẻ.';

	/// vi: 'Ngày này không có dữ liệu.'
	String get nothingKnown => 'Ngày này không có dữ liệu.';

	/// vi: 'Số liệu còn lưu'
	String get storedTitle => 'Số liệu còn lưu';

	/// vi: '(other) {Chi tiết từng app được giữ {count} ngày. Sau đó chỉ còn số tổng và điểm sức khoẻ.}'
	String storedReason({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Chi tiết từng app được giữ ${count} ngày. Sau đó chỉ còn số tổng và điểm sức khoẻ.',
	);

	/// vi: 'Không rõ hôm đó bạn làm việc bao lâu.'
	String get workUnknown => 'Không rõ hôm đó bạn làm việc bao lâu.';

	/// vi: 'Dùng máy'
	String get screenTime => 'Dùng máy';

	/// vi: '7 ngày qua'
	String get lastSevenDays => '7 ngày qua';

	/// vi: 'Làm việc'
	String get workColumn => 'Làm việc';

	/// vi: 'Điểm'
	String get scoreColumn => 'Điểm';

	/// vi: 'Chỉ còn số tổng'
	String get noDetails => 'Chỉ còn số tổng';

	/// vi: 'Điểm trung bình'
	String get averageScore => 'Điểm trung bình';

	/// vi: '{weekday} {day}'
	String weekRow({required Object weekday, required Object day}) => '${weekday} ${day}';

	/// vi: 'Bạn làm việc nhiều nhất từ <work>{start} đến {end} giờ</work>, chiếm {share}% cả tuần.'
	String weekPeak({required Object start, required Object end, required Object share}) => 'Bạn làm việc nhiều nhất từ <work>${start} đến ${end} giờ</work>, chiếm ${share}% cả tuần.';

	/// vi: 'Bạn đã làm việc <work>{work}</work>.'
	String weekWork({required Object work}) => 'Bạn đã làm việc <work>${work}</work>.';

	/// vi: 'Chưa có thời gian làm việc.'
	String get weekNoWork => 'Chưa có thời gian làm việc.';

	/// vi: 'Chưa có gì được ghi lại.'
	String get weekEmpty => 'Chưa có gì được ghi lại.';

	/// vi: '(other) {<work>{work}</work> làm việc trong {count} ngày có dữ liệu.}'
	String monthWork({required num n, required Object work, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '<work>${work}</work> làm việc trong ${count} ngày có dữ liệu.',
	);

	/// vi: '(other) {<work>{work}</work> làm việc trong {count} ngày.}'
	String monthWorkOfSomeDays({required num n, required Object work, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '<work>${work}</work> làm việc trong ${count} ngày.',
	);

	/// vi: 'Điểm sức khoẻ trung bình là <total>{score}</total>.'
	String monthAverageScore({required Object score}) => 'Điểm sức khoẻ trung bình là <total>${score}</total>.';

	/// vi: 'Tháng này chưa có gì được ghi lại.'
	String get thisMonthEmpty => 'Tháng này chưa có gì được ghi lại.';

	/// vi: 'Tháng này không có dữ liệu.'
	String get monthEmpty => 'Tháng này không có dữ liệu.';

	/// vi: 'Điểm {score}'
	String score({required Object score}) => 'Điểm ${score}';

	/// vi: '(other) {Dải ngày được giữ {count} ngày, sau đó còn giờ làm việc và điểm sức khoẻ.}'
	String olderDays({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Dải ngày được giữ ${count} ngày, sau đó còn giờ làm việc và điểm sức khoẻ.',
	);

	/// vi: '(other) {Có {count} ngày không rõ giờ làm việc.}'
	String daysWithoutWorkTime({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Có ${count} ngày không rõ giờ làm việc.',
	);

	/// vi: 'Không có thời gian làm việc'
	String get factNoWork => 'Không có thời gian làm việc';

	/// vi: 'Làm việc {time}'
	String factWork({required Object time}) => 'Làm việc ${time}';

	/// vi: 'Dùng máy {time}'
	String factTotal({required Object time}) => 'Dùng máy ${time}';

	/// vi: 'Điểm sức khoẻ {score}'
	String factScore({required Object score}) => 'Điểm sức khoẻ ${score}';

	/// vi: 'Không có dữ liệu'
	String get factNothing => 'Không có dữ liệu';
}

// Path: input
class Translations$input$vi {
	Translations$input$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: '(other) {Mở {count} lần}'
	String opens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Mở ${count} lần',
	);

	/// vi: '(other) {{count} phím}'
	String keyPresses({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} phím',
	);

	/// vi: '(other) {{count} lần bấm chuột}'
	String mouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} lần bấm chuột',
	);

	/// vi: 'gõ phím {time}'
	String typingTime({required Object time}) => 'gõ phím ${time}';

	/// vi: 'dùng chuột {time}'
	String mouseTime({required Object time}) => 'dùng chuột ${time}';

	/// vi: 'chưa có số liệu phím và chuột'
	String get noData => 'chưa có số liệu phím và chuột';

	/// vi: '(other) {Mở app {count} lần}'
	String appOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Mở app ${count} lần',
	);

	/// vi: 'Gõ phím {typing} · dùng chuột {mouse}'
	String dayTimes({required Object typing, required Object mouse}) => 'Gõ phím ${typing} · dùng chuột ${mouse}';

	/// vi: '(other) {Mở {count} lần}'
	String shortOpens({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Mở ${count} lần',
	);

	/// vi: '(other) {{count} bấm}'
	String shortMouseClicks({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} bấm',
	);

	/// vi: 'gõ {time}'
	String shortTypingTime({required Object time}) => 'gõ ${time}';

	/// vi: 'chuột {time}'
	String shortMouseTime({required Object time}) => 'chuột ${time}';

	/// vi: '{facts}.'
	String asSentence({required Object facts}) => '${facts}.';

	/// vi: 'Phím và chuột'
	String get privacyLabel => 'Phím và chuột';

	/// vi: 'Chỉ đếm số lần'
	String get privacyValue => 'Chỉ đếm số lần';

	/// vi: 'App đếm số phím và lần bấm, không bao giờ ghi lại phím nào được gõ.'
	String get privacyMeaning => 'App đếm số phím và lần bấm, không bao giờ ghi lại phím nào được gõ.';
}

// Path: menuBar
class Translations$menuBar$vi {
	Translations$menuBar$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Mở brainrot'
	String get open => 'Mở brainrot';

	/// vi: 'Thoát'
	String get quit => 'Thoát';

	/// vi: 'Tập trung 25 phút'
	String get start25 => 'Tập trung 25 phút';

	/// vi: 'Mở app'
	String get openApp => 'Mở app';

	/// vi: 'Làm việc {time}'
	String working({required Object time}) => 'Làm việc ${time}';

	/// vi: 'Chưa có thời gian làm việc'
	String get nothingYet => 'Chưa có thời gian làm việc';

	/// vi: 'Tạm dừng'
	String get pause => 'Tạm dừng';

	/// vi: 'Tiếp tục'
	String get resume => 'Tiếp tục';

	/// vi: 'Kết thúc'
	String get end => 'Kết thúc';

	/// vi: 'Còn lại {clock}'
	String remaining({required Object clock}) => 'Còn lại ${clock}';

	/// vi: 'Tạm dừng, còn {clock}'
	String pausedRemaining({required Object clock}) => 'Tạm dừng, còn ${clock}';

	/// vi: 'brainrot, làm việc {time}'
	String itemLabel({required Object time}) => 'brainrot, làm việc ${time}';

	/// vi: '{type}, {remaining}'
	String runningItemLabel({required Object type, required Object remaining}) => '${type}, ${remaining}';

	/// vi: 'Dải hôm nay, chưa có dữ liệu'
	String get stripLabelEmpty => 'Dải hôm nay, chưa có dữ liệu';

	/// vi: 'Dải hôm nay: làm việc {work}, dùng máy {total}'
	String stripLabel({required Object work, required Object total}) => 'Dải hôm nay: làm việc ${work}, dùng máy ${total}';

	/// vi: 'Tắt màn hình'
	String get screenOff => 'Tắt màn hình';

	/// vi: 'Màn hình tắt sau {time}. Bấm để huỷ.'
	String screenOffIn({required Object time}) => 'Màn hình tắt sau ${time}. Bấm để huỷ.';

	/// vi: 'Không tắt được màn hình. macOS không thực hiện lệnh này.'
	String get screenOffFailed => 'Không tắt được màn hình. macOS không thực hiện lệnh này.';

	/// vi: 'Sắp hết giờ cho {app}'
	String limitNearTitle({required Object app}) => 'Sắp hết giờ cho ${app}';

	/// vi: 'Còn {time} trong giới hạn hôm nay.'
	String limitNearBody({required Object time}) => 'Còn ${time} trong giới hạn hôm nay.';

	/// vi: 'Hết giờ cho {app}'
	String limitOverTitle({required Object app}) => 'Hết giờ cho ${app}';

	/// vi: 'Bạn đã dùng hết giới hạn hôm nay.'
	String get limitReachedBody => 'Bạn đã dùng hết giới hạn hôm nay.';

	/// vi: 'Đã quá giới hạn hôm nay {time}.'
	String limitOverBody({required Object time}) => 'Đã quá giới hạn hôm nay ${time}.';

	/// vi: 'Thông báo đang tắt'
	String get notificationsOffTitle => 'Thông báo đang tắt';

	/// vi: 'Bật trong {systemSettings} › {notifications} › brainrot để nhận nhắc khi cửa sổ đang ẩn.'
	String notificationsOffBody({required Object systemSettings, required Object notifications}) => 'Bật trong ${systemSettings} › ${notifications} › brainrot để nhận nhắc khi cửa sổ đang ẩn.';
}

// Path: rules
class Translations$rules$vi {
	Translations$rules$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Mỗi app một dòng, chỉnh hết tại đây.'
	String get title => 'Mỗi app một dòng, chỉnh hết tại đây.';

	/// vi: 'Tìm app'
	String get searchHint => 'Tìm app';

	/// vi: 'App'
	String get columnApp => 'App';

	/// vi: 'Nhóm'
	String get columnGroup => 'Nhóm';

	/// vi: 'Giới hạn mỗi ngày'
	String get columnLimit => 'Giới hạn mỗi ngày';

	/// vi: 'Nhắc sau'
	String get columnReminder => 'Nhắc sau';

	/// vi: 'Hôm nay'
	String get columnToday => 'Hôm nay';

	/// vi: 'Không'
	String get none => 'Không';

	/// vi: 'Chưa ghi lại app nào. Bảng sẽ đầy dần khi bạn dùng máy.'
	String get emptyTable => 'Chưa ghi lại app nào. Bảng sẽ đầy dần khi bạn dùng máy.';

	/// vi: 'Không có app nào khớp.'
	String get noMatches => 'Không có app nào khớp.';

	/// vi: '(other) {Xem thêm {count} app}'
	String showMoreApps({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Xem thêm ${count} app',
	);

	/// vi: 'Nhóm của {app}'
	String groupOf({required Object app}) => 'Nhóm của ${app}';

	/// vi: 'Giới hạn mỗi ngày của {app}'
	String limitOf({required Object app}) => 'Giới hạn mỗi ngày của ${app}';

	/// vi: 'Nhắc nhở cho {app}'
	String reminderOf({required Object app}) => 'Nhắc nhở cho ${app}';

	/// vi: '{what}: {value}'
	String cellLabel({required Object what, required Object value}) => '${what}: ${value}';

	/// vi: '{app} hôm nay: {time}'
	String todayOf({required Object app, required Object time}) => '${app} hôm nay: ${time}';

	/// vi: 'Chỉ trong giờ làm việc'
	String get workHoursOnly => 'Chỉ trong giờ làm việc';

	/// vi: 'Nhắc từ 9h đến 17h, thứ Hai đến thứ Sáu.'
	String get workHoursMeaning => 'Nhắc từ 9h đến 17h, thứ Hai đến thứ Sáu.';

	/// vi: '{time}'
	String reminderAfter({required Object time}) => '${time}';

	/// vi: '{time} · giờ làm'
	String reminderInWorkHours({required Object time}) => '${time} · giờ làm';

	/// vi: 'Theo dõi'
	String get tracking => 'Theo dõi';

	/// vi: 'Đang bật'
	String get trackingOn => 'Đang bật';

	/// vi: 'Tạm dừng'
	String get trackingOff => 'Tạm dừng';

	/// vi: 'Coi là rời máy sau'
	String get idleLabel => 'Coi là rời máy sau';

	/// vi: 'Giữ dữ liệu trong'
	String get keepLabel => 'Giữ dữ liệu trong';

	/// vi: '(other) {{count} ngày}'
	String keepValue({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} ngày',
	);

	/// vi: 'Chi tiết cũ hơn tự xoá; số tổng và điểm sức khoẻ vẫn giữ.'
	String get keepMeaning => 'Chi tiết cũ hơn tự xoá; số tổng và điểm sức khoẻ vẫn giữ.';

	/// vi: 'Ngôn ngữ'
	String get language => 'Ngôn ngữ';

	/// vi: 'Theo máy'
	String get languageOfMac => 'Theo máy';

	/// vi: 'Thông báo'
	String get notifications => 'Thông báo';

	/// vi: 'Đang bật'
	String get notificationsOn => 'Đang bật';

	/// vi: 'Đang tắt'
	String get notificationsOff => 'Đang tắt';

	/// vi: 'Chưa bật'
	String get notificationsNotAsked => 'Chưa bật';

	/// vi: 'Để nhận nhắc nhở khi cửa sổ đang ẩn.'
	String get notificationsMeaning => 'Để nhận nhắc nhở khi cửa sổ đang ẩn.';

	/// vi: 'Bật thông báo'
	String get allowNotifications => 'Bật thông báo';

	/// vi: 'Mở {systemSettings}'
	String openSystemSettings({required Object systemSettings}) => 'Mở ${systemSettings}';

	/// vi: 'Xoá toàn bộ dữ liệu'
	String get deleteAll => 'Xoá toàn bộ dữ liệu';

	/// vi: 'Xoá toàn bộ dữ liệu?'
	String get deleteTitle => 'Xoá toàn bộ dữ liệu?';

	/// vi: 'Sẽ xoá mọi thứ đã ghi: thời gian dùng máy, số phím và lần bấm chuột, số liệu app chạy ngầm, điểm sức khoẻ từng ngày, phiên tập trung và lịch đã hẹn, chuỗi tập trung, mẫu sử dụng, lịch sử nhắc nhở và cảnh báo giới hạn. Không hoàn tác được.'
	String get deleteWhat => 'Sẽ xoá mọi thứ đã ghi: thời gian dùng máy, số phím và lần bấm chuột, số liệu app chạy ngầm, điểm sức khoẻ từng ngày, phiên tập trung và lịch đã hẹn, chuỗi tập trung, mẫu sử dụng, lịch sử nhắc nhở và cảnh báo giới hạn. Không hoàn tác được.';

	/// vi: 'Giữ lại những gì bạn đã đặt: nhóm app, giới hạn, nhắc nhở, và cài đặt.'
	String get deleteKept => 'Giữ lại những gì bạn đã đặt: nhóm app, giới hạn, nhắc nhở, và cài đặt.';

	/// vi: 'Bản brainrot cũ còn để lại dữ liệu trên máy này. Phần đó không bị xoá theo. Muốn xoá, hãy vào Finder và xoá:'
	String get deleteOldVersion => 'Bản brainrot cũ còn để lại dữ liệu trên máy này. Phần đó không bị xoá theo. Muốn xoá, hãy vào Finder và xoá:';

	/// vi: 'Xoá'
	String get delete => 'Xoá';

	/// vi: 'Huỷ'
	String get cancel => 'Huỷ';
}

// Path: volume
class Translations$volume$vi {
	Translations$volume$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Volume'
	String get tab => 'Volume';

	/// vi: 'Phần của trang'
	String get tabsLabel => 'Phần của trang';

	/// vi: 'Có thể dọn khoảng <total>{size}</total>.'
	String headline({required Object size}) => 'Có thể dọn khoảng <total>${size}</total>.';

	/// vi: 'Đang đo xem dọn được bao nhiêu.'
	String get firstMeasuring => 'Đang đo xem dọn được bao nhiêu.';

	/// vi: 'Không đo được dung lượng trên máy này.'
	String get unavailable => 'Không đo được dung lượng trên máy này.';

	/// vi: 'Các số là ước lượng: tệp dùng chung bằng hard link hay bản sao APFS giải phóng ít hơn khi xoá.'
	String get approximateMeaning => 'Các số là ước lượng: tệp dùng chung bằng hard link hay bản sao APFS giải phóng ít hơn khi xoá.';

	/// vi: 'Đo lúc {time}.'
	String measuredWhen({required Object time}) => 'Đo lúc ${time}.';

	/// vi: 'Đang đo…'
	String get measuringNow => 'Đang đo…';

	/// vi: 'Đo lại'
	String get remeasure => 'Đo lại';

	/// vi: 'Đã dùng {size}'
	String diskUsed({required Object size}) => 'Đã dùng ${size}';

	/// vi: 'Trong đó dọn được {size}'
	String diskClearable({required Object size}) => 'Trong đó dọn được ${size}';

	/// vi: 'Còn trống {size}'
	String diskFree({required Object size}) => 'Còn trống ${size}';

	/// vi: 'Ổ đĩa: {used}, {clearable}, {free}'
	String diskBarLabel({required Object used, required Object clearable, required Object free}) => 'Ổ đĩa: ${used}, ${clearable}, ${free}';

	late final Translations$volume$groupTitle$vi groupTitle = Translations$volume$groupTitle$vi._(_root);
	late final Translations$volume$groupMeaning$vi groupMeaning = Translations$volume$groupMeaning$vi._(_root);

	/// vi: 'Không có gì đáng kể.'
	String get emptyGroup => 'Không có gì đáng kể.';

	/// vi: '(other) {Xem thêm {count} mục, {size}}'
	String showMore({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Xem thêm ${count} mục, ${size}',
	);

	/// vi: 'Thu gọn'
	String get showLess => 'Thu gọn';

	/// vi: 'Dọn'
	String get clearButton => 'Dọn';

	/// vi: 'Mở trong Finder'
	String get openInFinder => 'Mở trong Finder';

	/// vi: 'Dọn {name}'
	String clearButtonLabel({required Object name}) => 'Dọn ${name}';

	/// vi: 'Dọn {name}?'
	String clearQuestion({required Object name}) => 'Dọn ${name}?';

	/// vi: 'Mở {name} trong Finder'
	String openInFinderLabel({required Object name}) => 'Mở ${name} trong Finder';

	/// vi: '{name}, {size}'
	String rowLabel({required Object name, required Object size}) => '${name}, ${size}';

	/// vi: 'macOS không cho đọc'
	String get unreadable => 'macOS không cho đọc';

	/// vi: 'macOS không cho brainrot đọc thư mục này vì nó thuộc về một chương trình khác, nên chưa biết ở đây có bao nhiêu. Nếu bạn đã từ chối khi macOS hỏi, câu trả lời đó có hiệu lực đến khi brainrot thoát. Muốn được hỏi lại, hãy thoát brainrot, mở lại rồi bấm "{button}". Trong {systemSettings} chỉ có {privacyAndSecurity} › {fullDiskAccess} mở được thư mục này, nhưng nó mở nhiều hơn thế rất nhiều, và brainrot không cần đến nó.'
	String unreadableMeaning({required Object button, required Object systemSettings, required Object privacyAndSecurity, required Object fullDiskAccess}) => 'macOS không cho brainrot đọc thư mục này vì nó thuộc về một chương trình khác, nên chưa biết ở đây có bao nhiêu. Nếu bạn đã từ chối khi macOS hỏi, câu trả lời đó có hiệu lực đến khi brainrot thoát. Muốn được hỏi lại, hãy thoát brainrot, mở lại rồi bấm "${button}". Trong ${systemSettings} chỉ có ${privacyAndSecurity} › ${fullDiskAccess} mở được thư mục này, nhưng nó mở nhiều hơn thế rất nhiều, và brainrot không cần đến nó.';

	/// vi: 'macOS đang hỏi bạn'
	String get asking => 'macOS đang hỏi bạn';

	/// vi: 'macOS đang hỏi có cho brainrot truy cập dữ liệu của app khác không, vì thư mục này thuộc về một chương trình khác. Hãy tìm câu hỏi đó, có thể nó nằm sau một cửa sổ khác. Khi bạn chưa trả lời thì chưa biết ở đây có bao nhiêu.'
	String get askingMeaning => 'macOS đang hỏi có cho brainrot truy cập dữ liệu của app khác không, vì thư mục này thuộc về một chương trình khác. Hãy tìm câu hỏi đó, có thể nó nằm sau một cửa sổ khác. Khi bạn chưa trả lời thì chưa biết ở đây có bao nhiêu.';

	/// vi: 'brainrot xem bên trong bộ nhớ đệm phân tích ảnh của macOS để đo những bản sao dở dang bị bỏ lại ở đó, và chỉ dọn chúng khi bạn yêu cầu. Trong các bản sao đó không có ảnh hay tài liệu nào.'
	String get askingReason => 'brainrot xem bên trong bộ nhớ đệm phân tích ảnh của macOS để đo những bản sao dở dang bị bỏ lại ở đó, và chỉ dọn chúng khi bạn yêu cầu. Trong các bản sao đó không có ảnh hay tài liệu nào.';

	Map<String, String> get entryName => {
		'go-build': 'Bộ nhớ đệm build của Go',
		'go-mod': 'Kho module Go đã tải',
		'gradle': 'Bộ nhớ đệm Gradle',
		'npm-cache': 'Bộ nhớ đệm npm',
		'npx': 'Gói npx đã chạy',
		'uv': 'Bộ nhớ đệm uv',
		'bun': 'Bộ nhớ đệm Bun',
		'updaters': 'Bản cập nhật còn sót lại',
		'homebrew': 'Bộ nhớ đệm Homebrew',
		'goimports': 'Bộ nhớ đệm goimports',
		'electron': 'Bộ nhớ đệm Electron',
		'electron-builder': 'Bộ nhớ đệm electron-builder',
		'pip': 'Bộ nhớ đệm pip',
		'pnpm': 'Bộ nhớ đệm pnpm',
		'xcode-derived': 'Bộ nhớ đệm build của Xcode',
		'claude-vm': 'Máy ảo của app Claude',
		'android-avd': 'Máy ảo Android',
		'codex-runtimes': 'Runtime của Codex',
		'codebase-memory': 'Chỉ mục của codebase-memory',
		'playwright': 'Trình duyệt của Playwright',
		'photo-analysis': 'Bản sao dở dang của phân tích ảnh macOS',
		'simulators': 'Máy ảo iOS của Xcode',
		'docker': 'Docker',
		'chrome': 'Bộ nhớ đệm Chrome',
		'puppeteer': 'Trình duyệt của Puppeteer',
		'camoufox': 'Trình duyệt của Camoufox',
		'camoucat': 'Trình duyệt của Camoucat',
		'claude-code': 'Bản cũ của Claude Code',
		'unity-library': 'Thư mục Library của dự án Unity',
		'tmp': 'Thư mục lớn trong /private/tmp',
		'apple-intelligence': 'Model của Apple Intelligence',
	};
	Map<String, String> get entryObject => {
		'go-build': 'bộ nhớ đệm build của Go',
		'go-mod': 'kho module Go đã tải',
		'gradle': 'bộ nhớ đệm Gradle',
		'npm-cache': 'bộ nhớ đệm npm',
		'npx': 'gói npx đã chạy',
		'uv': 'bộ nhớ đệm uv',
		'bun': 'bộ nhớ đệm Bun',
		'updaters': 'bản cập nhật còn sót lại',
		'homebrew': 'bộ nhớ đệm Homebrew',
		'goimports': 'bộ nhớ đệm goimports',
		'electron': 'bộ nhớ đệm Electron',
		'electron-builder': 'bộ nhớ đệm electron-builder',
		'pip': 'bộ nhớ đệm pip',
		'pnpm': 'bộ nhớ đệm pnpm',
		'xcode-derived': 'bộ nhớ đệm build của Xcode',
		'claude-vm': 'máy ảo của app Claude',
		'android-avd': 'máy ảo Android',
		'codex-runtimes': 'runtime của Codex',
		'codebase-memory': 'chỉ mục của codebase-memory',
		'playwright': 'trình duyệt của Playwright',
		'photo-analysis': 'bản sao dở dang của phân tích ảnh macOS',
		'simulators': 'máy ảo iOS của Xcode',
		'docker': 'Docker',
		'chrome': 'bộ nhớ đệm Chrome',
		'puppeteer': 'trình duyệt của Puppeteer',
		'camoufox': 'trình duyệt của Camoufox',
		'camoucat': 'trình duyệt của Camoucat',
		'claude-code': 'bản cũ của Claude Code',
		'unity-library': 'thư mục Library của dự án Unity',
		'tmp': 'thư mục lớn trong /private/tmp',
		'apple-intelligence': 'model của Apple Intelligence',
	};
	Map<String, String> get consequence => {
		'go-build': 'Go build lại từ đầu; lần build sau chậm hơn.',
		'go-mod': 'Go tải lại module khi cần; module riêng tư cần quyền truy cập.',
		'gradle': 'Gradle tải về và build lại khi cần.',
		'npm-cache': 'npm tải lại gói khi cần.',
		'npx': 'npx tải lại gói ở lần chạy sau. Chỉ dọn những gói không có tiến trình nào đang chạy từ đó.',
		'uv': 'uv tải lại gói khi cần.',
		'bun': 'Bun tải lại gói khi cần.',
		'updaters': 'App nào đang chờ cập nhật sẽ tải lại bản cập nhật.',
		'homebrew': 'Homebrew tải lại khi cần.',
		'goimports': 'goimports dựng lại bộ đệm khi chạy.',
		'electron': 'Electron tải lại khi build app.',
		'electron-builder': 'electron-builder tải lại khi đóng gói app.',
		'pip': 'pip tải lại gói khi cần.',
		'pnpm': 'pnpm tải lại gói khi cần.',
		'xcode-derived': 'Xcode build lại từ đầu.',
		'claude-vm': 'Là máy ảo app Claude đang dùng; app sẽ phải tải lại từ đầu. Dọn trong chính app Claude.',
		'android-avd': 'Là các máy ảo Android cùng dữ liệu trong đó. Xoá máy không dùng trong Android Studio, mục Device Manager.',
		'codex-runtimes': 'Là runtime các công cụ đã tải; chúng tải lại khi cần đến.',
		'codebase-memory': 'Là chỉ mục mã nguồn của công cụ codebase-memory; xoá thì nó phải lập chỉ mục lại từ đầu.',
		'playwright': 'Xoá an toàn, nhưng trước lần chạy test sau bạn phải chạy "npx playwright install" để tải lại trình duyệt. Chỉ xoá những trình duyệt và công cụ mà Playwright đã tải về; mọi thứ khác trong thư mục này được giữ nguyên, chẳng hạn hồ sơ trình duyệt của Playwright MCP, nơi lưu các phiên đăng nhập của bạn.',
		'photo-analysis': 'Chỉ xoá những bản sao model mà phần phân tích ảnh của macOS tạo dở rồi bỏ lại; trong đó không có ảnh hay tài liệu nào. Model đã hoàn tất được giữ nguyên, và bản sao nào đang được dùng hoặc vừa được ghi thì để lại.',
		'simulators': 'Là các máy ảo iOS cùng dữ liệu trong đó. Xoá máy không dùng trong Xcode; lệnh "xcrun simctl delete unavailable" chỉ xoá những máy mà bản Xcode này không còn hỗ trợ.',
		'docker': 'Image đã xoá thì phải build hay pull lại khi cần.',
		'chrome': 'Chrome tải lại trang và hình ảnh khi cần; lúc đầu các trang mở chậm hơn một chút. Dấu trang, lịch sử và mật khẩu không nằm ở đây. Hãy thoát Chrome trước khi dọn.',
		'puppeteer': 'Xoá an toàn, nhưng trước lần chạy sau bạn phải chạy "npx puppeteer browsers install" để tải lại trình duyệt.',
		'camoufox': 'Xoá an toàn, nhưng trước lần chạy sau bạn phải tải lại trình duyệt, bằng "python3 -m camoufox fetch" nếu bạn dùng gói Python, hoặc "npx camoufox-js fetch" nếu bạn dùng gói npm camoufox-js. Camoufox nay đã đổi tên thành Camoucat. Các gói camoucat mới vẫn dùng thư mục này chừng nào chúng chưa có thư mục riêng; với các gói đó, lệnh là "python3 -m camoucat fetch" hoặc "npx camoucat fetch".',
		'camoucat': 'Xoá an toàn, nhưng trước lần chạy sau bạn phải tải lại trình duyệt, bằng "python3 -m camoucat fetch" nếu bạn dùng gói Python, hoặc "npx camoucat fetch" nếu bạn dùng gói npm.',
		'claude-code': 'Chỉ xoá những bản Claude Code cũ không còn dùng. Bản mà lệnh claude đang trỏ tới được giữ nguyên, và bản nào đang chạy hoặc vừa được ghi thì để lại. Claude Code không cần đến các bản cũ; muốn quay lại một bản cũ thì phải cài lại.',
		'unity-library': 'Unity tạo lại thư mục Library khi bạn mở dự án lần sau; lần mở đó sẽ chậm, vì Unity phải nhập và biên dịch lại mọi thứ. Chỉ những gì nằm trong Library bị xoá; Assets, Packages, ProjectSettings, UserSettings, Build và mọi thứ khác của dự án được giữ nguyên.',
		'tmp': 'Là những thư mục mà chương trình và script để lại trong /private/tmp. App này không xoá chúng, vì không biết được còn script nào cần đến hay không. Hãy xem trong Finder rồi tự xoá những thư mục bạn biết chắc là không cần nữa. macOS cũng tự xoá ở đó những tệp đã hơn ba ngày không ai đọc hay sửa.',
		'apple-intelligence': 'macOS tự xoá các model này khi cần chỗ trống, nên sau khi tắt, con số ở đây có thể vẫn giữ nguyên một thời gian.',
	};

	/// vi: 'Trong máy ảo của OrbStack'
	String get dockerPlace => 'Trong máy ảo của OrbStack';

	/// vi: 'Image không dùng {images} · bộ đệm build {cache}'
	String dockerSummary({required Object images, required Object cache}) => 'Image không dùng ${images} · bộ đệm build ${cache}';

	/// vi: '(other) {{count} volume hiện không có container nào, giữ {size}. App này không xoá volume vì đó có thể là dữ liệu thật, như cơ sở dữ liệu của một project; chỉ dọn được trong OrbStack hoặc bằng lệnh docker.}'
	String dockerVolumes({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} volume hiện không có container nào, giữ ${size}. App này không xoá volume vì đó có thể là dữ liệu thật, như cơ sở dữ liệu của một project; chỉ dọn được trong OrbStack hoặc bằng lệnh docker.',
	);

	/// vi: 'Dọn {size}'
	String dockerPruneButton({required Object size}) => 'Dọn ${size}';

	/// vi: 'Dọn {size} phần thừa của Docker'
	String dockerPruneButtonLabel({required Object size}) => 'Dọn ${size} phần thừa của Docker';

	/// vi: 'Dọn phần thừa của Docker'
	String get dockerPruneLabel => 'Dọn phần thừa của Docker';

	/// vi: 'Dọn phần thừa của Docker?'
	String get dockerPruneQuestion => 'Dọn phần thừa của Docker?';

	late final Translations$volume$dockerPruneMeaning$vi dockerPruneMeaning = Translations$volume$dockerPruneMeaning$vi._(_root);
	late final Translations$volume$dockerConfirmBody$vi dockerConfirmBody = Translations$volume$dockerConfirmBody$vi._(_root);

	/// vi: 'Image có tên mà không container nào dùng'
	String get images => 'Image có tên mà không container nào dùng';

	/// vi: 'Xoá'
	String get deleteImage => 'Xoá';

	/// vi: 'Xoá image {image}'
	String deleteImageLabel({required Object image}) => 'Xoá image ${image}';

	/// vi: 'không có tag'
	String get imageWithoutTag => 'không có tag';

	/// vi: '(other) {còn {count} tên khác}'
	String imageOtherNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'còn ${count} tên khác',
	);

	/// vi: 'không rõ ngày tạo'
	String get createdUnknown => 'không rõ ngày tạo';

	/// vi: 'tạo hôm nay'
	String get createdToday => 'tạo hôm nay';

	/// vi: 'tạo hôm qua'
	String get createdYesterday => 'tạo hôm qua';

	/// vi: '(other) {tạo {count} ngày trước}'
	String createdDaysAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'tạo ${count} ngày trước',
	);

	/// vi: '(other) {tạo {count} tháng trước}'
	String createdMonthsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'tạo ${count} tháng trước',
	);

	/// vi: '(other) {tạo hơn {count} năm trước}'
	String createdYearsAgo({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'tạo hơn ${count} năm trước',
	);

	/// vi: '(other) {Xem thêm {count} image, {size}}'
	String moreImages({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Xem thêm ${count} image, ${size}',
	);

	/// vi: '(other) {{count} image khác không có trong danh sách: xoá từng cái hầu như không thêm được chỗ trống, vì dữ liệu của chúng dùng chung với image khác hoặc vốn rất nhỏ.}'
	String smallImages({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: '${count} image khác không có trong danh sách: xoá từng cái hầu như không thêm được chỗ trống, vì dữ liệu của chúng dùng chung với image khác hoặc vốn rất nhỏ.',
	);

	/// vi: 'Xoá image'
	String get imageDialogTitle => 'Xoá image';

	/// vi: 'Xoá image này?'
	String get imageDialogQuestion => 'Xoá image này?';

	/// vi: '(other) {Đây là {count} tên của cùng một image, và sẽ mất cùng với nó.}'
	String imageHasNames({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Đây là ${count} tên của cùng một image, và sẽ mất cùng với nó.',
	);

	/// vi: 'Khoảng {size} chỉ image này giữ sẽ bị xoá hẳn, không hoàn tác được. Khi cần thì phải pull lại; image build ở máy này mà chưa push lên đâu thì phải build lại.'
	String imageConfirmBody({required Object size}) => 'Khoảng ${size} chỉ image này giữ sẽ bị xoá hẳn, không hoàn tác được. Khi cần thì phải pull lại; image build ở máy này mà chưa push lên đâu thì phải build lại.';

	/// vi: 'Đang xem có container nào dùng image này không…'
	String get imageChecking => 'Đang xem có container nào dùng image này không…';

	/// vi: 'Đang xoá image…'
	String get imageDeleting => 'Đang xoá image…';

	/// vi: '(other) {Chưa xoá: image này đang được container {containers} dùng.}'
	String imageInUse({required num n, required Object containers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Chưa xoá: image này đang được container ${containers} dùng.',
	);

	/// vi: 'Image này không còn đúng như lúc hỏi, nên dừng lại. Danh sách đã được đọc lại.'
	String get imageChanged => 'Image này không còn đúng như lúc hỏi, nên dừng lại. Danh sách đã được đọc lại.';

	/// vi: 'Docker không cho xoá image này; có thể một image hay container khác cần đến nó.'
	String get imageRefused => 'Docker không cho xoá image này; có thể một image hay container khác cần đến nó.';

	/// vi: 'Docker không trả lời, nên chưa xoá gì cả. Thử lại sau.'
	String get imageSilent => 'Docker không trả lời, nên chưa xoá gì cả. Thử lại sau.';

	/// vi: 'Docker ngừng trả lời hoặc báo lỗi trong lúc xoá, nên chưa rõ image còn hay mất. Danh sách đã được đọc lại.'
	String get imageFailed => 'Docker ngừng trả lời hoặc báo lỗi trong lúc xoá, nên chưa rõ image còn hay mất. Danh sách đã được đọc lại.';

	/// vi: '(other) {Trước đó image đã mất tên {names}.}'
	String imageNamesGone({required num n, required Object names}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Trước đó image đã mất tên ${names}.',
	);

	/// vi: 'Đã xoá image. Docker không cho biết đã giải phóng được bao nhiêu.'
	String get imageDeletedUnknownSize => 'Đã xoá image. Docker không cho biết đã giải phóng được bao nhiêu.';

	/// vi: 'Đã xoá image, nhưng hầu như không thêm được chỗ trống: dữ liệu của nó vẫn có image khác dùng.'
	String get imageDeletedNothingFreed => 'Đã xoá image, nhưng hầu như không thêm được chỗ trống: dữ liệu của nó vẫn có image khác dùng.';

	/// vi: 'Đã xoá image. Đã giải phóng khoảng {size}, theo số Docker báo.'
	String imageDeleted({required Object size}) => 'Đã xoá image. Đã giải phóng khoảng ${size}, theo số Docker báo.';

	/// vi: 'Đang dọn trong Docker…'
	String get dockerClearing => 'Đang dọn trong Docker…';

	/// vi: 'Đã giải phóng khoảng {size}, theo số Docker báo.'
	String dockerFreed({required Object size}) => 'Đã giải phóng khoảng ${size}, theo số Docker báo.';

	/// vi: 'Docker ngừng trả lời trong lúc dọn, nên chưa rõ đã dọn được bao nhiêu. Xem lại trong OrbStack rồi đo lại.'
	String get dockerFailed => 'Docker ngừng trả lời trong lúc dọn, nên chưa rõ đã dọn được bao nhiêu. Xem lại trong OrbStack rồi đo lại.';

	/// vi: 'Khoảng {size} trong {place} sẽ bị xoá hẳn, không đưa vào {trash} và không hoàn tác được.'
	String confirmBody({required Object size, required Object place, required Object trash}) => 'Khoảng ${size} trong ${place} sẽ bị xoá hẳn, không đưa vào ${trash} và không hoàn tác được.';

	/// vi: 'Huỷ'
	String get cancel => 'Huỷ';

	/// vi: 'Xoá hẳn'
	String get confirmClear => 'Xoá hẳn';

	/// vi: 'Đang xem có gì đang dùng không…'
	String get checking => 'Đang xem có gì đang dùng không…';

	/// vi: '(other) {Chưa dọn: {programs} đang dùng chỗ này. Đóng chương trình đó rồi thử lại.}'
	String inUse({required num n, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Chưa dọn: ${programs} đang dùng chỗ này. Đóng chương trình đó rồi thử lại.',
	);

	/// vi: 'tiến trình {pid}'
	String unnamedProgram({required Object pid}) => 'tiến trình ${pid}';

	/// vi: 'Gradle đang chạy ngầm và giữ chỗ này, nhưng không build gì. Lần build sau Gradle tự chạy lại.'
	String get gradleIdle => 'Gradle đang chạy ngầm và giữ chỗ này, nhưng không build gì. Lần build sau Gradle tự chạy lại.';

	/// vi: 'Để sau'
	String get later => 'Để sau';

	/// vi: 'Dừng Gradle rồi dọn'
	String get stopGradle => 'Dừng Gradle rồi dọn';

	/// vi: 'Gradle đang build, nên chưa dọn. Đợi build xong rồi thử lại.'
	String get gradleBuilding => 'Gradle đang build, nên chưa dọn. Đợi build xong rồi thử lại.';

	/// vi: 'Đang dừng Gradle…'
	String get gradleStopping => 'Đang dừng Gradle…';

	/// vi: '(other) {Đã yêu cầu dừng nhưng {helpers} vẫn đang chạy, nên chưa dọn gì cả. Thử lại sau ít phút.}'
	String gradleStays({required num n, required Object helpers}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Đã yêu cầu dừng nhưng ${helpers} vẫn đang chạy, nên chưa dọn gì cả. Thử lại sau ít phút.',
	);

	/// vi: 'Không kiểm tra được có app nào đang dùng chỗ này không, nên chưa dọn gì cả.'
	String get checkFailed => 'Không kiểm tra được có app nào đang dùng chỗ này không, nên chưa dọn gì cả.';

	/// vi: 'Thư mục không còn đúng như mong đợi, nên chưa dọn gì cả.'
	String get unsafePath => 'Thư mục không còn đúng như mong đợi, nên chưa dọn gì cả.';

	/// vi: 'macOS không cho đọc thư mục này, nên chưa dọn gì cả.'
	String get unreadableNow => 'macOS không cho đọc thư mục này, nên chưa dọn gì cả.';

	Map<String, String> get holdsData => {
		'camoufox': 'Thư mục này có thể còn chứa các phiên trình duyệt mà Camoucat Pro lưu lại (trong pro/profiles), là thứ không tải lại được, nên chưa dọn gì cả.',
	};

	/// vi: 'macOS đang hỏi có cho brainrot đọc thư mục này không. Hãy trả lời câu hỏi đó, có thể nó nằm sau một cửa sổ khác. Sau đó việc kiểm tra sẽ tiếp tục.'
	String get askingNow => 'macOS đang hỏi có cho brainrot đọc thư mục này không. Hãy trả lời câu hỏi đó, có thể nó nằm sau một cửa sổ khác. Sau đó việc kiểm tra sẽ tiếp tục.';

	/// vi: 'Chưa dọn: các bản sao này đang được dùng hoặc vừa được ghi. Thử lại sau ít phút.'
	String get copiesBusy => 'Chưa dọn: các bản sao này đang được dùng hoặc vừa được ghi. Thử lại sau ít phút.';

	/// vi: '(other) {Đang dọn… đã xoá {count} mục, {size}.}'
	String clearing({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Đang dọn… đã xoá ${count} mục, ${size}.',
	);

	/// vi: 'Dừng'
	String get stop => 'Dừng';

	/// vi: 'Đóng'
	String get close => 'Đóng';

	/// vi: 'Đã giải phóng {size}, đo bằng chỗ trống tăng thêm.'
	String freed({required Object size}) => 'Đã giải phóng ${size}, đo bằng chỗ trống tăng thêm.';

	/// vi: '(other) {Đã dọn xong: xoá {count} mục, {size}. Chỗ trống tăng thêm không đo được lần này.}'
	String clearedWithoutDf({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Đã dọn xong: xoá ${count} mục, ${size}. Chỗ trống tăng thêm không đo được lần này.',
	);

	/// vi: '(other) {Đã dừng sau {count} mục, {size}; phần còn lại giữ nguyên.}'
	String stoppedAfter({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Đã dừng sau ${count} mục, ${size}; phần còn lại giữ nguyên.',
	);

	/// vi: 'Đã dừng, chưa xoá gì.'
	String get stoppedBeforeAny => 'Đã dừng, chưa xoá gì.';

	/// vi: '(other) {Không xoá được {count} mục: {reasons}.}'
	String leftBehind({required num n, required Object count, required Object reasons}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Không xoá được ${count} mục: ${reasons}.',
	);

	late final Translations$volume$leftReason$vi leftReason = Translations$volume$leftReason$vi._(_root);

	/// vi: '(other) {Giữ lại {count} gói vì {programs} đang dùng.}'
	String skippedInUse({required num n, required Object count, required Object programs}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Giữ lại ${count} gói vì ${programs} đang dùng.',
	);

	/// vi: '(other) {Giữ lại {count} bản sao đang được dùng hoặc vừa được ghi.}'
	String copiesKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Giữ lại ${count} bản sao đang được dùng hoặc vừa được ghi.',
	);

	/// vi: 'Chưa dọn: các bản cũ này đang chạy hoặc vừa được ghi. Đóng những phiên Claude Code đang dùng chúng rồi thử lại.'
	String get versionsBusy => 'Chưa dọn: các bản cũ này đang chạy hoặc vừa được ghi. Đóng những phiên Claude Code đang dùng chúng rồi thử lại.';

	/// vi: '(other) {Giữ lại {count} bản đang chạy hoặc vừa được ghi.}'
	String versionsKept({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Giữ lại ${count} bản đang chạy hoặc vừa được ghi.',
	);

	/// vi: 'Không xác định được lệnh claude đang trỏ tới bản nào, nên chưa dọn gì cả.'
	String get currentUnknown => 'Không xác định được lệnh claude đang trỏ tới bản nào, nên chưa dọn gì cả.';

	/// vi: 'Thư mục từ {size} trở lên'
	String largeFolders({required Object size}) => 'Thư mục từ ${size} trở lên';

	/// vi: '(other) {Xem thêm {count} thư mục, {size}}'
	String moreFolders({required num n, required Object count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Xem thêm ${count} thư mục, ${size}',
	);

	/// vi: 'Không dùng Apple Intelligence? Tắt trong {systemSettings} › {pane}. Khi đó các tính năng cần đến nó, như "{writingTools}" và Image Playground, sẽ ngừng hoạt động.'
	String appleIntelligenceAdvice({required Object systemSettings, required Object pane, required Object writingTools}) => 'Không dùng Apple Intelligence? Tắt trong ${systemSettings} › ${pane}. Khi đó các tính năng cần đến nó, như "${writingTools}" và Image Playground, sẽ ngừng hoạt động.';

	/// vi: 'macOS không cho brainrot xem bên trong các thư mục này, nên không biết model của Apple Intelligence đang chiếm bao nhiêu. Khi Apple Intelligence đang bật, chúng thường chiếm vài GB; khi đã tắt, macOS tự xoá chúng lúc cần chỗ trống.'
	String get appleIntelligenceUnmeasured => 'macOS không cho brainrot xem bên trong các thư mục này, nên không biết model của Apple Intelligence đang chiếm bao nhiêu. Khi Apple Intelligence đang bật, chúng thường chiếm vài GB; khi đã tắt, macOS tự xoá chúng lúc cần chỗ trống.';

	/// vi: 'Ẩn ghi chú này'
	String get appleIntelligenceHide => 'Ẩn ghi chú này';

	/// vi: 'Ẩn ghi chú về Apple Intelligence'
	String get appleIntelligenceHideLabel => 'Ẩn ghi chú về Apple Intelligence';

	/// vi: 'Ghi chú về Apple Intelligence đang được ẩn.'
	String get appleIntelligenceHidden => 'Ghi chú về Apple Intelligence đang được ẩn.';

	/// vi: 'Hiện lại'
	String get appleIntelligenceShow => 'Hiện lại';

	/// vi: 'Hiện lại ghi chú về Apple Intelligence'
	String get appleIntelligenceShowLabel => 'Hiện lại ghi chú về Apple Intelligence';

	/// vi: 'brainrot không đọc được thư mục này, nên chưa biết ở đây có bao nhiêu.'
	String get unreadableFolder => 'brainrot không đọc được thư mục này, nên chưa biết ở đây có bao nhiêu.';

	/// vi: 'Library của dự án Unity {name}'
	String unityRow({required Object name}) => 'Library của dự án Unity ${name}';

	/// vi: 'Có dự án Unity? Chọn thư mục chứa chúng để dọn thư mục Library của từng dự án.'
	String get unityOffer => 'Có dự án Unity? Chọn thư mục chứa chúng để dọn thư mục Library của từng dự án.';

	/// vi: 'Chọn thư mục…'
	String get chooseFolder => 'Chọn thư mục…';

	/// vi: '(other) {Tìm dự án Unity trong các thư mục này, sâu tối đa {count} cấp:}'
	String unityFolders({required num n, required Object count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('vi'))(n,
		other: 'Tìm dự án Unity trong các thư mục này, sâu tối đa ${count} cấp:',
	);

	/// vi: 'Thêm thư mục…'
	String get addFolder => 'Thêm thư mục…';

	/// vi: 'Bỏ'
	String get removeFolder => 'Bỏ';

	/// vi: 'Bỏ {folder} khỏi các thư mục tìm dự án Unity'
	String removeFolderLabel({required Object folder}) => 'Bỏ ${folder} khỏi các thư mục tìm dự án Unity';

	/// vi: 'Chưa thấy dự án Unity nào có thư mục Library từ {size} trở lên.'
	String unityNoneFound({required Object size}) => 'Chưa thấy dự án Unity nào có thư mục Library từ ${size} trở lên.';

	late final Translations$volume$folderTrouble$vi folderTrouble = Translations$volume$folderTrouble$vi._(_root);
	late final Translations$volume$folderRefused$vi folderRefused = Translations$volume$folderRefused$vi._(_root);

	/// vi: 'Chọn thư mục chứa các dự án Unity'
	String get folderChooserMessage => 'Chọn thư mục chứa các dự án Unity';

	/// vi: 'Chọn'
	String get folderChooserButton => 'Chọn';

	/// vi: 'Chưa dọn: dự án này có tệp Temp/UnityLockfile, dấu hiệu là Unity đang mở nó, và chưa chắc đó là tệp sót lại sau khi Unity bị treo. Đóng Unity rồi thử lại; nếu Unity vừa bị treo, hãy thử lại sau {time}.'
	String unityLocked({required Object time}) => 'Chưa dọn: dự án này có tệp Temp/UnityLockfile, dấu hiệu là Unity đang mở nó, và chưa chắc đó là tệp sót lại sau khi Unity bị treo. Đóng Unity rồi thử lại; nếu Unity vừa bị treo, hãy thử lại sau ${time}.';
}

// Path: ui.group
class Translations$ui$group$vi {
	Translations$ui$group$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Làm việc'
	String get work => 'Làm việc';

	/// vi: 'Xao nhãng'
	String get distracting => 'Xao nhãng';

	/// vi: 'Khác'
	String get other => 'Khác';
}

// Path: ui.focusType
class Translations$ui$focusType$vi {
	Translations$ui$focusType$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Làm việc'
	String get work => 'Làm việc';

	/// vi: 'Học'
	String get study => 'Học';

	/// vi: 'Sáng tạo'
	String get creative => 'Sáng tạo';

	/// vi: 'Tập trung'
	String get general => 'Tập trung';

	/// vi: 'Pomodoro'
	String get pomodoro => 'Pomodoro';

	/// vi: 'Làm sâu'
	String get deepWork => 'Làm sâu';

	/// vi: 'Họp'
	String get meeting => 'Họp';

	/// vi: 'Nghỉ'
	String get activeBreak => 'Nghỉ';
}

// Path: ui.achievement
class Translations$ui$achievement$vi {
	Translations$ui$achievement$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Khởi đầu tốt: 5 phiên tập trung.'
	String get focusStarter => 'Khởi đầu tốt: 5 phiên tập trung.';

	/// vi: 'Bậc thầy tập trung: 10 phiên.'
	String get focusMaster => 'Bậc thầy tập trung: 10 phiên.';

	/// vi: 'Làm sâu: hôm nay đã tập trung 2 giờ.'
	String get deepWorker => 'Làm sâu: hôm nay đã tập trung 2 giờ.';

	/// vi: 'Huyền thoại: 20 phiên liên tiếp trở lên.'
	String get focusLegend => 'Huyền thoại: 20 phiên liên tiếp trở lên.';
}

// Path: background.sort
class Translations$background$sort$vi {
	Translations$background$sort$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'CPU'
	String get cpu => 'CPU';

	/// vi: 'Bộ nhớ'
	String get memory => 'Bộ nhớ';

	/// vi: 'Chạy ngầm'
	String get background => 'Chạy ngầm';
}

// Path: background.heat
class Translations$background$heat$vi {
	Translations$background$heat$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'bình thường'
	String get normal => 'bình thường';

	/// vi: 'ấm'
	String get warm => 'ấm';

	/// vi: 'nóng'
	String get hot => 'nóng';

	/// vi: 'rất nóng'
	String get veryHot => 'rất nóng';
}

// Path: history.yesterday
class Translations$history$yesterday$vi {
	Translations$history$yesterday$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Hôm qua bạn dành <work>{work}</work> cho công việc, trong <total>{total}</total> dùng máy.'
	String workAndTotal({required Object work, required Object total}) => 'Hôm qua bạn dành <work>${work}</work> cho công việc, trong <total>${total}</total> dùng máy.';

	/// vi: 'Hôm qua bạn không dành thời gian cho công việc, trong <total>{total}</total> dùng máy.'
	String noWorkButTotal({required Object total}) => 'Hôm qua bạn không dành thời gian cho công việc, trong <total>${total}</total> dùng máy.';

	/// vi: 'Hôm qua bạn dành <work>{work}</work> cho công việc.'
	String work({required Object work}) => 'Hôm qua bạn dành <work>${work}</work> cho công việc.';

	/// vi: 'Hôm qua bạn không dành thời gian cho công việc.'
	String get noWork => 'Hôm qua bạn không dành thời gian cho công việc.';

	/// vi: 'Hôm qua bạn dùng máy <total>{total}</total>.'
	String total({required Object total}) => 'Hôm qua bạn dùng máy <total>${total}</total>.';
}

// Path: history.thatDay
class Translations$history$thatDay$vi {
	Translations$history$thatDay$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Hôm đó bạn dành <work>{work}</work> cho công việc, trong <total>{total}</total> dùng máy.'
	String workAndTotal({required Object work, required Object total}) => 'Hôm đó bạn dành <work>${work}</work> cho công việc, trong <total>${total}</total> dùng máy.';

	/// vi: 'Hôm đó bạn không dành thời gian cho công việc, trong <total>{total}</total> dùng máy.'
	String noWorkButTotal({required Object total}) => 'Hôm đó bạn không dành thời gian cho công việc, trong <total>${total}</total> dùng máy.';

	/// vi: 'Hôm đó bạn dành <work>{work}</work> cho công việc.'
	String work({required Object work}) => 'Hôm đó bạn dành <work>${work}</work> cho công việc.';

	/// vi: 'Hôm đó bạn không dành thời gian cho công việc.'
	String get noWork => 'Hôm đó bạn không dành thời gian cho công việc.';

	/// vi: 'Hôm đó bạn dùng máy <total>{total}</total>.'
	String total({required Object total}) => 'Hôm đó bạn dùng máy <total>${total}</total>.';
}

// Path: volume.groupTitle
class Translations$volume$groupTitle$vi {
	Translations$volume$groupTitle$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Dọn được ngay'
	String get clearNow => 'Dọn được ngay';

	/// vi: 'Cần bạn xem trước'
	String get reviewFirst => 'Cần bạn xem trước';

	/// vi: 'Chỉ macOS dọn được'
	String get advice => 'Chỉ macOS dọn được';
}

// Path: volume.groupMeaning
class Translations$volume$groupMeaning$vi {
	Translations$volume$groupMeaning$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Tự tạo lại khi cần; chỉ chậm hơn ở lần build hay lần tải sau.'
	String get clearNow => 'Tự tạo lại khi cần; chỉ chậm hơn ở lần build hay lần tải sau.';

	/// vi: 'Chứa dữ liệu hoặc thứ phải cài lại thủ công; xem rồi dọn trong app của nó.'
	String get reviewFirst => 'Chứa dữ liệu hoặc thứ phải cài lại thủ công; xem rồi dọn trong app của nó.';

	/// vi: 'App này không bao giờ xoá những tệp này và không tính chúng vào phần dọn được.'
	String get advice => 'App này không bao giờ xoá những tệp này và không tính chúng vào phần dọn được.';
}

// Path: volume.dockerPruneMeaning
class Translations$volume$dockerPruneMeaning$vi {
	Translations$volume$dockerPruneMeaning$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: '"{button}" chỉ xoá image không ai dùng và không có tên.'
	String images({required Object button}) => '"${button}" chỉ xoá image không ai dùng và không có tên.';

	/// vi: '"{button}" chỉ xoá phần bộ đệm build không còn dùng.'
	String cache({required Object button}) => '"${button}" chỉ xoá phần bộ đệm build không còn dùng.';

	/// vi: '"{button}" chỉ xoá image không ai dùng và không có tên, cùng phần bộ đệm build không còn dùng.'
	String both({required Object button}) => '"${button}" chỉ xoá image không ai dùng và không có tên, cùng phần bộ đệm build không còn dùng.';
}

// Path: volume.dockerConfirmBody
class Translations$volume$dockerConfirmBody$vi {
	Translations$volume$dockerConfirmBody$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Image không ai dùng và không có tên ({images}) sẽ bị xoá hẳn, không hoàn tác được. Image đã xoá thì phải build hay pull lại. Container, image có tên và volume được giữ nguyên.'
	String images({required Object images}) => 'Image không ai dùng và không có tên (${images}) sẽ bị xoá hẳn, không hoàn tác được. Image đã xoá thì phải build hay pull lại. Container, image có tên và volume được giữ nguyên.';

	/// vi: 'Phần bộ đệm build không còn dùng ({cache}) sẽ bị xoá hẳn, không hoàn tác được. Container, image có tên và volume được giữ nguyên.'
	String cache({required Object cache}) => 'Phần bộ đệm build không còn dùng (${cache}) sẽ bị xoá hẳn, không hoàn tác được. Container, image có tên và volume được giữ nguyên.';

	/// vi: 'Image không ai dùng và không có tên ({images}) cùng phần bộ đệm build không còn dùng ({cache}) sẽ bị xoá hẳn, không hoàn tác được. Image đã xoá thì phải build hay pull lại. Container, image có tên và volume được giữ nguyên.'
	String both({required Object images, required Object cache}) => 'Image không ai dùng và không có tên (${images}) cùng phần bộ đệm build không còn dùng (${cache}) sẽ bị xoá hẳn, không hoàn tác được. Image đã xoá thì phải build hay pull lại. Container, image có tên và volume được giữ nguyên.';
}

// Path: volume.leftReason
class Translations$volume$leftReason$vi {
	Translations$volume$leftReason$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'không có quyền'
	String get permission => 'không có quyền';

	/// vi: 'đang bận'
	String get busy => 'đang bận';

	/// vi: 'nằm trên ổ khác'
	String get otherVolume => 'nằm trên ổ khác';

	/// vi: 'không còn đúng như mong đợi'
	String get unsafe => 'không còn đúng như mong đợi';

	/// vi: 'lỗi khác'
	String get unknown => 'lỗi khác';
}

// Path: volume.folderTrouble
class Translations$volume$folderTrouble$vi {
	Translations$volume$folderTrouble$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'không còn thấy thư mục này'
	String get missing => 'không còn thấy thư mục này';

	/// vi: 'macOS không cho đọc'
	String get unreadable => 'macOS không cho đọc';

	/// vi: 'không còn là thư mục thật của bạn'
	String get unsafe => 'không còn là thư mục thật của bạn';
}

// Path: volume.folderRefused
class Translations$volume$folderRefused$vi {
	Translations$volume$folderRefused$vi._(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// vi: 'Chưa thêm: đó là thư mục nhà của bạn hoặc thư mục chứa nó. App này không bao giờ tìm khắp thư mục nhà; hãy chọn thư mục chứa các dự án.'
	String get home => 'Chưa thêm: đó là thư mục nhà của bạn hoặc thư mục chứa nó. App này không bao giờ tìm khắp thư mục nhà; hãy chọn thư mục chứa các dự án.';

	/// vi: 'Chưa thêm: thư mục đó nằm ngoài thư mục nhà của bạn hoặc trên ổ đĩa khác. App này chỉ dọn bên trong thư mục nhà.'
	String get outside => 'Chưa thêm: thư mục đó nằm ngoài thư mục nhà của bạn hoặc trên ổ đĩa khác. App này chỉ dọn bên trong thư mục nhà.';

	/// vi: 'Chưa thêm: thư mục đó nằm trong ~/Library hoặc {trash}, nơi chứa dữ liệu của các chương trình và được macOS bảo vệ.'
	String protected({required Object trash}) => 'Chưa thêm: thư mục đó nằm trong ~/Library hoặc ${trash}, nơi chứa dữ liệu của các chương trình và được macOS bảo vệ.';

	/// vi: 'Chưa thêm: đó không phải là một thư mục thật của bạn.'
	String get unusable => 'Chưa thêm: đó không phải là một thư mục thật của bạn.';

	/// vi: 'Chưa thêm: macOS không cho brainrot đọc thư mục đó. Nếu macOS hỏi có cho brainrot truy cập thư mục này không, hãy cho phép rồi chọn lại.'
	String get unreadable => 'Chưa thêm: macOS không cho brainrot đọc thư mục đó. Nếu macOS hỏi có cho brainrot truy cập thư mục này không, hãy cho phép rồi chọn lại.';
}
