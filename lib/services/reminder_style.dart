import 'package:shared_preferences/shared_preferences.dart';

/// What a reminder sounds like. Files are made by branding/sounds.py.
enum Tone {
  porcelain('Porcelain', 'Two taps on a cup'),
  page('Page turn', 'A calendar sheet landing'),
  clock('Desk clock', 'Tick, tock'),
  marimba('Marimba', 'Three warm notes'),
  glass('Glass', 'One clear ring'),
  morning('Morning', 'Slow and quiet'),
  phone("Phone's own sound", 'Whatever your phone uses'),
  silent('Silent', 'Shows without a sound');

  const Tone(this.label, this.about);
  final String label;
  final String about;

  /// The sound file in the app, if it has one.
  String? get file => switch (this) {
    phone || silent => null,
    _ => 'tone_$name',
  };
}

/// How reminders look and sound on this phone. Not synced: each phone has its
/// own volume, lock screen and habits.
class ReminderStyle {
  const ReminderStyle({
    this.on = true,
    this.tone = Tone.porcelain,
    this.vibrate = true,
    this.lockScreen = true,
    this.hidePrices = false,
    this.usualMinute = 540,
  });

  factory ReminderStyle.read(SharedPreferences p) => ReminderStyle(
    on: p.getBool('reminders_on') ?? true,
    tone:
        Tone.values.asNameMap()[p.getString('reminder_tone')] ?? Tone.porcelain,
    vibrate: p.getBool('reminder_vibrate') ?? true,
    lockScreen: p.getBool('reminder_lock_screen') ?? true,
    hidePrices: p.getBool('reminder_hide_prices') ?? false,
    usualMinute: p.getInt('reminder_minute') ?? 540,
  );

  /// Off stops every reminder without touching the items.
  final bool on;
  final Tone tone;
  final bool vibrate;

  /// Whether reminders show while the phone is locked.
  final bool lockScreen;
  final bool hidePrices;

  /// The time of day new items start with, in minutes after midnight.
  final int usualMinute;

  Future<void> write(SharedPreferences p) async {
    await p.setBool('reminders_on', on);
    await p.setString('reminder_tone', tone.name);
    await p.setBool('reminder_vibrate', vibrate);
    await p.setBool('reminder_lock_screen', lockScreen);
    await p.setBool('reminder_hide_prices', hidePrices);
    await p.setInt('reminder_minute', usualMinute);
  }

  ReminderStyle copyWith({
    bool? on,
    Tone? tone,
    bool? vibrate,
    bool? lockScreen,
    bool? hidePrices,
    int? usualMinute,
  }) => ReminderStyle(
    on: on ?? this.on,
    tone: tone ?? this.tone,
    vibrate: vibrate ?? this.vibrate,
    lockScreen: lockScreen ?? this.lockScreen,
    hidePrices: hidePrices ?? this.hidePrices,
    usualMinute: usualMinute ?? this.usualMinute,
  );

  /// Android fixes a channel's sound and vibration when it is made, so each
  /// combination needs its own.
  String get channel => 'reminders_${tone.name}${vibrate ? '' : '_still'}';
}
