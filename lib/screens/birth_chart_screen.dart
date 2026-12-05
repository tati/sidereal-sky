import 'dart:math' show sin, pi;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/delphi_text_styles.dart';
import '../services/birth_info_service.dart';
import '../services/chart_service.dart';
import '../services/models/birth_city.dart';
import '../services/models/chart_result.dart';
import '../utils/astro_utils.dart';
import '../widgets/moon_phase_widget.dart';
import 'city_search_sheet.dart';

const _background = Color(0xFF1a0a2e);
const _gold = Color(0xFFDBA54A);
const _purple = Color(0xFF3D1A52);

const _planetSymbols = {
  'Sun': '☀️', 'Moon': '🌙', 'Mercury': '☿', 'Venus': '♀',
  'Mars': '♂', 'Jupiter': '♃', 'Saturn': '♄', 'Uranus': '♅',
  'Neptune': '♆', 'Pluto': '♇',
};

const _signSymbols = {
  'Aries': '♈', 'Taurus': '♉', 'Gemini': '♊', 'Cancer': '♋',
  'Leo': '♌', 'Virgo': '♍', 'Libra': '♎', 'Scorpio': '♏',
  'Sagittarius': '♐', 'Capricorn': '♑', 'Aquarius': '♒', 'Pisces': '♓',
};

const _sunSignText = {
  'Aries': 'Bold and direct, you lead with instinct before overthinking. You\'re energized by challenge and allergic to waiting around. When you want something, you go after it immediately, and you\'d rather make a mistake moving forward than stall out being careful. People are drawn to your confidence, even when it ruffles feathers.',
  'Taurus': 'Steady and grounded, you build things that last. Comfort and consistency aren\'t boring to you; they\'re the foundation everything else stands on. You move at your own pace, and no amount of pressure speeds you up once you\'ve decided how something should go. Once you commit to a person, a project, or a path, you rarely let go of it easily.',
  'Gemini': 'Quick-minded and endlessly curious, you\'re happiest juggling ideas and conversations. Variety keeps you alive, and routine without novelty wears you down fast. You pick up new skills and interests quickly, often moving on before anyone else has caught up. People come to you when they want something explained in a way that actually makes sense.',
  'Cancer': 'Deeply feeling and protective, you lead with intuition and care. Home, literal or emotional, matters more to you than most people realize. You remember details about the people you love and show up for them in quiet, consistent ways. Underneath a soft exterior is someone who will defend the people they care about fiercely.',
  'Leo': 'Warm, expressive, and magnetic, you\'re built to be seen. You give generously, and you expect loyalty in return. There\'s a natural confidence in how you carry yourself, even in rooms where you don\'t know anyone. When you commit to something, you go all in, and you want the people around you to match that energy.',
  'Virgo': 'Precise and quietly devoted, you notice what others miss. You show love through fixing, improving, and showing up reliably. You hold yourself to high standards, sometimes higher than anyone else would expect of you. People trust you because you follow through, even on the small things nobody else would bother with.',
  'Libra': 'Charming and fair-minded, you seek balance in everything: relationships, aesthetics, decisions. Conflict genuinely unsettles you, and you\'ll go out of your way to smooth things over before they escalate. You have a natural sense for what looks and feels right, and people often lean on your judgment without realizing how much thought you put into it.',
  'Scorpio': 'Intense and private, you feel everything at full volume but reveal little. Trust, once earned, runs deep, and once someone crosses you, it\'s difficult to fully let it go. You\'re drawn to what\'s hidden beneath the surface, in people and in situations, and you rarely settle for the easy, obvious answer.',
  'Sagittarius': 'Restless and optimistic, you\'re chasing meaning, not comfort. Freedom isn\'t a want for you; it\'s a requirement, and feeling boxed in by routine or obligation can make you genuinely miserable. You\'re honest to a fault, sometimes too blunt for the room, but people respect that they always know where they stand with you.',
  'Capricorn': 'Disciplined and ambitious, you play the long game. Respect means more to you than applause, and you\'d rather be quietly effective than loudly praised. You take responsibility seriously, often more than your share of it, and you measure your worth by what you\'ve actually built rather than how it looks from the outside.',
  'Aquarius': 'Independent and idea-driven, you see the world a few steps ahead of everyone else. Belonging matters less to you than staying true to your own mind, even when that means standing apart from the group. You\'re drawn to causes bigger than yourself, and you\'d rather be right and alone than agreeable and wrong.',
  'Pisces': 'Dreamy and empathic, you absorb the emotional undercurrent of every room you\'re in. Imagination is where you actually live, and the line between what\'s real and what you feel is often blurrier for you than for other people. You give generously of your time and emotional energy, sometimes at your own expense.',
};

const _moonSignText = {
  'Aries': 'Emotionally, you react fast and move on fast. You\'d rather confront a feeling head-on than sit with it, and bottling things up isn\'t really in your nature. Your moods show up immediately and visibly; there\'s rarely a question of what you\'re feeling in the moment. Once it passes, though, it genuinely passes; you don\'t tend to hold grudges the way some signs do.',
  'Taurus': 'You need emotional stability like you need air. Comfort, routine, and physical safety calm your nervous system, and sudden change can leave you feeling unmoored even when nothing is actually wrong. You process feelings slowly and privately, and you\'re not easily talked out of how you feel once you\'ve settled into it.',
  'Gemini': 'You process feelings by talking them out. Silence with unresolved emotion is almost unbearable for you, and you\'ll often think out loud just to understand what you\'re actually feeling. Your moods shift quickly, and you can go from upset to curious to fine again faster than the people around you can keep up.',
  'Cancer': 'Your moods run deep and tidal. You feel safest when you\'re nurturing someone or being nurtured in return, and you notice emotional undercurrents in a room before anyone says a word. Old memories and attachments stay close to the surface for you, and the past has a way of resurfacing in how you feel about the present.',
  'Leo': 'You need to feel emotionally seen and appreciated. Being overlooked cuts deeper than you let on, even if you cover it with confidence. When you feel loved and valued, you\'re warm and generous in return, but withdrawal of attention can sting more than you\'d ever admit out loud.',
  'Virgo': 'You manage emotions by organizing them, naming the problem, fixing what\'s fixable. Anxiety shows up as over-preparation, a need to control the details so the bigger feeling stays manageable. You\'re hardest on yourself, often holding your own emotional reactions to a standard you\'d never expect from anyone else.',
  'Libra': 'You\'re emotionally attuned to others before yourself. Disharmony in a relationship can throw off your whole internal balance, and you\'ll often set aside your own feelings to keep the peace. You crave partnership and genuinely feel steadier when you\'re not navigating things alone.',
  'Scorpio': 'Your emotional world runs intense and private. You don\'t do surface-level feelings; everything goes deep or not at all, and you\'re naturally guarded about who gets to see the real depth of what you feel. Betrayal, even small, tends to leave a lasting mark, but so does genuine loyalty.',
  'Sagittarius': 'You process feelings by moving, physically, mentally, or geographically. Sitting still with sadness isn\'t your style; you\'d rather find the next thing to look forward to than dwell. You bounce back quickly, often finding humor or meaning in situations that would flatten other people for weeks.',
  'Capricorn': 'You keep your emotions controlled and rarely show vulnerability. Being needed often feels safer than needing someone, and asking for emotional support doesn\'t come naturally to you. You carry more quietly than people realize, and when you do let your guard down, it means something real.',
  'Aquarius': 'You experience emotions almost intellectually, analyzing feelings instead of just feeling them. Detachment is a defense mechanism, a way of staying objective when things get overwhelming. You care deeply about people in general, sometimes more easily than you connect with the person right in front of you.',
  'Pisces': 'Your emotions blend easily with others\' feelings; you can lose track of where theirs end and yours begin. You absorb moods from the people and environments around you, which makes you deeply empathetic but also easily drained. Alone time isn\'t optional for you; it\'s how you recover your own emotional center.',
};

// Date/time picker colors. ColorScheme.dark() defaults its secondary and
// tertiary colors to a bright teal, which the AM/PM toggle uses, so pin
// every accent to the app's gold.
final ThemeData _pickerTheme = ThemeData.dark().copyWith(
  colorScheme: const ColorScheme.dark(
    primary: _gold,
    onPrimary: _background,
    secondary: _gold,
    onSecondary: _background,
    tertiary: _gold,
    onTertiary: _background,
    tertiaryContainer: Color(0xFF5A3A2A),
    onTertiaryContainer: _gold,
    surface: _purple,
  ),
);

const _risingSignText = {
  'Aries': 'You walk into a room like you\'re already halfway through it. People read you as direct, energetic, and ready to go, sometimes before they\'ve learned your name. First impressions of you are rarely neutral.',
  'Taurus': 'You come across as calm, steady, and unhurried, the person others relax around. There\'s a grounded, easy confidence in how you carry yourself. People trust you quickly, even if it takes you a while to warm up.',
  'Gemini': 'You meet the world with curiosity and quick wit. People notice how fast you pick up on things and how easily you start a conversation. You can seem lighter or more restless than you actually feel.',
  'Cancer': 'Your first impression is soft and approachable; people sense they can trust you with something real. You read a room before you step into it. Underneath the warmth, you\'re careful about who gets close.',
  'Leo': 'You arrive with presence, even when you\'re not trying to. People notice your warmth, your style, and the way you light up when you\'re engaged. Others often look to you to set the tone.',
  'Virgo': 'You come across as composed, observant, and quietly capable. People sense that you notice details, and they often come to you for help or advice. You may seem reserved at first, but it\'s attention, not distance.',
  'Libra': 'You lead with charm and grace. People find you easy to talk to, and you instinctively smooth the edges of a first meeting. Beauty and atmosphere matter to you, and it shows in how you present yourself.',
  'Scorpio': 'You give off an intensity people feel before they can name it. You tend to observe first and reveal little, which makes you magnetic and a little mysterious. People rarely forget meeting you.',
  'Sagittarius': 'You come across as open, friendly, and up for anything. Your humor and optimism make first meetings easy. People sense you\'re always looking toward the next idea, place, or adventure.',
  'Capricorn': 'You present as serious, capable, and older than your years. People assume you have things handled, and they\'re usually right. Your dry humor surprises anyone who takes that first impression at face value.',
  'Aquarius': 'You come across as a little unconventional, friendly but hard to pin down. People notice your independent streak and your original way of seeing things. You can seem detached at first, but usually you\'re just thinking.',
  'Pisces': 'Your first impression is gentle, dreamy, and kind. People sense your sensitivity and often open up to you without quite knowing why. You can blend into a room or become its emotional center, depending on the mood.',
};

Widget _privacyLink() {
  return GestureDetector(
    onTap: () => launchUrl(Uri.parse('https://www.delphicollective.org/sidereal-sky')),
    child: Text(
      'Privacy Policy',
      style: TextStyle(
        fontFamily: 'LibreBaskerville',
        fontSize: 12,
        color: Colors.white24,
        decoration: TextDecoration.underline,
        decorationColor: Colors.white24,
      ),
    ),
  );
}

class BirthChartScreen extends StatefulWidget {
  const BirthChartScreen({super.key});

  @override
  State<BirthChartScreen> createState() => _BirthChartScreenState();
}

class _BirthChartScreenState extends State<BirthChartScreen> {
  BirthInfo? _info;
  bool _isLoading = true;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final info = await BirthInfoService.load();
    if (!mounted) return;
    setState(() {
      _info = info;
      _isLoading = false;
    });
  }

  /// The form shows for new users, while editing, and for charts saved before
  /// birth city existed (they only need to add a city).
  bool get _showForm => _editing || _info == null || !_info!.isComplete;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white54, size: 18),
          tooltip: 'Back',
          onPressed: () => _editing ? setState(() => _editing = false) : Navigator.of(context).pop(),
        ),
        actions: [
          if (!_isLoading && !_showForm)
            GestureDetector(
              onTap: () => setState(() => _editing = true),
              onLongPress: kDebugMode
                  ? () async {
                      await BirthInfoService.clear();
                      setState(() => _info = null);
                    }
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text('Edit', style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white38)),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _gold))
            : _showForm
                ? _BirthFormView(
                    initial: _info,
                    needsCity: !_editing && _info != null && !_info!.isComplete,
                    onSaved: (info) => setState(() {
                      _info = info;
                      _editing = false;
                    }),
                  )
                : _BirthChartResultView(key: ValueKey(_info!.fingerprint), info: _info!),
      ),
    );
  }
}

// ── Form ──────────────────────────────────────────────────────────────────────

class _BirthFormView extends StatefulWidget {
  const _BirthFormView({required this.onSaved, this.initial, this.needsCity = false});
  final ValueChanged<BirthInfo> onSaved;
  final BirthInfo? initial;

  /// True for a chart saved before birth city existed.
  final bool needsCity;

  @override
  State<_BirthFormView> createState() => _BirthFormViewState();
}

class _BirthFormViewState extends State<_BirthFormView> {
  DateTime? _date;
  TimeOfDay? _time;
  bool _timeUnknown = false;
  BirthCity? _city;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      _date = DateTime(i.year, i.month, i.day);
      if (i.timeKnown) {
        _time = TimeOfDay(hour: i.hour!, minute: i.minute!);
      } else {
        _timeUnknown = true;
      }
      _city = i.city;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(1990),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(data: _pickerTheme, child: child!),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0),
      builder: (context, child) => Theme(data: _pickerTheme, child: child!),
    );
    if (picked != null) {
      setState(() {
        _time = picked;
        _timeUnknown = false;
      });
    }
  }

  Future<void> _pickCity() async {
    final city = await CitySearchSheet.show(context);
    if (city != null && mounted) setState(() => _city = city);
  }

  bool get _canSave => _date != null && (_time != null || _timeUnknown) && _city != null && !_saving;

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final info = BirthInfo(
      year: _date!.year,
      month: _date!.month,
      day: _date!.day,
      hour: _timeUnknown ? null : _time!.hour,
      minute: _timeUnknown ? null : _time!.minute,
      city: _city,
    );
    await BirthInfoService.save(info);
    widget.onSaved(info);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 8, 32, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('Your Birth Chart', style: delphiLabelStyle),
          const SizedBox(height: 8),
          Container(height: 2, width: 220, color: const Color(0xFF4A148C)),
          const SizedBox(height: 8),
          Text(
            widget.needsCity
                ? 'Add your birth city so we can place your Moon precisely and find your Rising sign.'
                : 'Enter your birth details to calculate your sidereal chart. Your details are saved only on this device.',
            style: delphiBodyStyle.copyWith(fontSize: 13, color: widget.needsCity ? _gold : Colors.white38),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          _formField(
            label: 'Birth Date',
            value: _date != null ? DateFormat('MMMM d, y').format(_date!) : null,
            placeholder: 'Select date',
            onTap: _pickDate,
            info: 'We need your birth date to show you the position of the stars at the time you were born.',
          ),
          const SizedBox(height: 16),
          _formField(
            label: 'Birth Time',
            value: _timeUnknown ? 'Unknown' : _time?.format(context),
            placeholder: 'Select time',
            onTap: _pickTime,
            dimmed: _timeUnknown,
            info: 'The Moon moves about half a degree an hour, and your Rising sign changes every couple of hours, '
                'so the exact time matters. If you don\'t know it, we\'ll show what we can from your birth date.',
          ),
          const SizedBox(height: 4),
          InkWell(
            key: const Key('time-unknown'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _timeUnknown = !_timeUnknown),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _timeUnknown,
                      activeColor: _gold,
                      checkColor: _background,
                      side: const BorderSide(color: Colors.white38),
                      onChanged: (v) => setState(() => _timeUnknown = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text("I don't know my birth time", style: delphiBodyStyle.copyWith(fontSize: 13, color: Colors.white60)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _formField(
            label: 'Birth City',
            value: _city?.displayName,
            placeholder: 'Search for a city',
            onTap: _pickCity,
            highlight: widget.needsCity && _city == null,
            info: 'Your birth city tells us which time zone you were born in, so your Moon is placed correctly, '
                'and where the horizon was, for your Rising sign. City search uses Apple Maps. '
                'Your city is saved only on this device.',
          ),
          const SizedBox(height: 40),
          GestureDetector(
            onTap: _canSave ? _save : null,
            child: AnimatedOpacity(
              opacity: _canSave ? 1.0 : 0.4,
              duration: const Duration(milliseconds: 200),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
                decoration: BoxDecoration(
                  color: _gold,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [BoxShadow(color: _gold.withOpacity(0.35), blurRadius: 24, spreadRadius: 2)],
                ),
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: _background, strokeWidth: 2))
                    : Text('Calculate My Chart', style: delphiBodyStyle.copyWith(color: _background, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _privacyLink(),
        ],
      ),
    );
  }

  void _showInfo(String message) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: const Color(0xFF1A0A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white70, height: 1.6)),
        ),
      ),
    );
  }

  Widget _formField({
    required String label,
    required String? value,
    required String placeholder,
    required VoidCallback onTap,
    required String info,
    bool dimmed = false,
    bool highlight = false,
  }) {
    final borderColor = highlight
        ? _gold
        : value != null && !dimmed
            ? _gold.withOpacity(0.4)
            : Colors.white12;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: delphiBodyItalicStyle.copyWith(color: _gold, fontSize: 14)),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: () => _showInfo(info),
              child: const Icon(Icons.info_outline, color: Colors.white24, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: _purple.withOpacity(0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              value ?? placeholder,
              style: delphiBodyStyle.copyWith(
                fontSize: 15,
                color: value == null ? Colors.white24 : (dimmed ? Colors.white38 : Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Chart Result ──────────────────────────────────────────────────────────────

class _BirthChartResultView extends StatefulWidget {
  const _BirthChartResultView({super.key, required this.info});
  final BirthInfo info;

  @override
  State<_BirthChartResultView> createState() => _BirthChartResultViewState();
}

class _BirthChartResultViewState extends State<_BirthChartResultView> with SingleTickerProviderStateMixin {
  // Same slow shimmer as the home screen's glows.
  late final AnimationController _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4800))..repeat();

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  double _glowLevel(double phase) {
    if (MediaQuery.of(context).disableAnimations) return 0.5;
    return 0.5 + 0.5 * sin(2 * pi * (_shimmer.value + phase));
  }

  bool _isLoading = true;
  String? _error;

  final Map<String, BodyPosition> _bodies = {};
  BodyPosition? _rising;
  String? _timeNote;

  BirthInfo get _info => widget.info;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  Future<void> _calculate() async {
    // A finished chart for these exact details is reused: birth positions never change.
    final cached = await BirthInfoService.loadChart(_info);
    if (!mounted) return;
    if (cached != null) {
      setState(() {
        _bodies
          ..clear()
          ..addAll(cached.bodies);
        _rising = cached.rising;
        _timeNote = cached.timeNote;
        _isLoading = false;
      });
      return;
    }

    try {
      // The Rising sign is calculated on the device, so it can show right away.
      _rising = ChartService.risingFor(_info);
      final chart = await ChartService.calculate(
        _info,
        onBody: (name, position) {
          if (!mounted) return;
          setState(() {
            _bodies[name] = position;
            // Show the chart as soon as the Sun and Moon are in; planets stream in after.
            if (_bodies.containsKey('Sun') && _bodies.containsKey('Moon')) _isLoading = false;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _bodies
          ..clear()
          ..addAll(chart.bodies);
        _rising = chart.rising;
        _timeNote = chart.timeNote;
        _isLoading = false;
      });
      if (chart.bodies.length == chartBodies.length) {
        await BirthInfoService.saveChart(_info, chart);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ChartException ? e.message : 'Could not calculate chart. Check your connection and try again.';
        _isLoading = false;
      });
    }
  }

  String _season(DateTime date, {required bool southern}) {
    final md = date.month * 100 + date.day;
    String s;
    if (md >= 320 && md <= 620) {
      s = 'Spring';
    } else if (md >= 621 && md <= 922) {
      s = 'Summer';
    } else if (md >= 923 && md <= 1220) {
      s = 'Fall';
    } else {
      s = 'Winter';
    }
    if (!southern) return s;
    return const {'Spring': 'Fall', 'Summer': 'Winter', 'Fall': 'Spring', 'Winter': 'Summer'}[s]!;
  }

  String _signImagePath(String sign) {
    const base = 'assets/images/Astrology Signs/';
    const signs = {
      'Aries', 'Taurus', 'Gemini', 'Cancer', 'Leo', 'Virgo',
      'Libra', 'Scorpio', 'Sagittarius', 'Capricorn', 'Aquarius', 'Pisces',
    };
    return '$base${signs.contains(sign) ? sign : 'Aries'}.png';
  }

  /// "The Moon moved from Libra into Scorpio on your birthday, around 3:40 PM. …"
  String _changeNote(String name, BodyPosition p) {
    final article = name == 'Sun' || name == 'Moon' ? 'The $name' : name;
    final when = p.changedAt == null ? '' : ', around ${DateFormat.jm().format(p.changedAt!)}';
    return '$article moved from ${p.fromSign} into ${p.toSign} on your birthday$when. '
        'Born before then? ${p.fromSign}. After? ${p.toSign}. Add your birth time for a precise answer.';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _gold),
            const SizedBox(height: 20),
            Text('Calculating your chart...', style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white54)),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white54), textAlign: TextAlign.center),
              const SizedBox(height: 28),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _error = null;
                    _isLoading = true;
                  });
                  _calculate();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  decoration: BoxDecoration(
                    color: _gold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _gold.withOpacity(0.4)),
                  ),
                  child: Text('Try Again', style: delphiBodyStyle.copyWith(color: _gold, fontSize: 14)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final sun = _bodies['Sun']!;
    final moon = _bodies['Moon']!;
    final city = _info.city!;
    final date = DateTime(_info.year, _info.month, _info.day);
    final timeLabel = _info.timeKnown
        ? DateFormat.jm().format(DateTime(2000, 1, 1, _info.hour!, _info.minute!))
        : 'time unknown';
    final phase = ChartService.moonPhaseFor(sun, moon);
    final moonPhase = phase.name;
    final ambiguous = [
      for (final name in chartBodies.keys)
        if (_bodies[name]?.isAmbiguous ?? false) name,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 56),
      child: Column(
        children: [
          Text('Your Birth Chart', style: delphiLabelStyle.copyWith(fontSize: 18)),
          const SizedBox(height: 4),
          Container(height: 2, width: 180, color: const Color(0xFF4A148C)),
          const SizedBox(height: 6),
          Text(
            '${DateFormat('MMMM d, y').format(date)} · $timeLabel',
            style: delphiHeaderStyle.copyWith(fontSize: 13, color: Colors.white60),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(city.displayName, style: delphiBodyStyle.copyWith(fontSize: 12, color: Colors.white38), textAlign: TextAlign.center),
          if (_timeNote != null) ...[
            const SizedBox(height: 8),
            Text(_timeNote!, style: delphiBodyItalicStyle.copyWith(fontSize: 11, color: Colors.white38), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 16),
          // The big three: Sun, Moon, Rising
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _bigThree(
                  circle: _glyph(sun.sign),
                  caption: '${_season(date, southern: city.isSouthernHemisphere)} Sun\nin ${sun.signLabel}',
                  phase: 0.0,
                ),
              ),
              Expanded(
                child: _bigThree(
                  circle: MoonPhaseWidget(phase: phase),
                  // "Full Moon" and "New Moon" already end in "Moon".
                  caption: '${moonPhase.endsWith('Moon') ? moonPhase : '$moonPhase Moon'}\nin ${moon.signLabel}',
                  phase: 0.33,
                ),
              ),
              Expanded(
                child: _bigThree(
                  circle: _rising != null
                      ? _glyph(_rising!.sign)
                      : Center(child: Text('?', style: delphiLabelStyle.copyWith(fontSize: 28, color: Colors.white24))),
                  caption: _rising != null
                      ? '${_rising!.sign}\nRising'
                      : _info.timeKnown
                          ? 'Rising\nnot defined this\nclose to the pole'
                          : 'Rising\nneeds birth time',
                  dim: _rising == null,
                  phase: 0.66,
                ),
              ),
            ],
          ),
          for (final name in ambiguous.where((n) => n == 'Sun' || n == 'Moon')) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _purple.withOpacity(0.35),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _gold.withOpacity(0.25)),
              ),
              child: Text(
                _changeNote(name, _bodies[name]!),
                style: delphiBodyStyle.copyWith(fontSize: 12, color: Colors.white70, height: 1.5),
              ),
            ),
          ],
          if (!_info.timeKnown) ...[
            const SizedBox(height: 10),
            Text(
              'Without a birth time, positions are shown for midday.',
              style: delphiBodyItalicStyle.copyWith(fontSize: 11, color: Colors.white38),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 14),
          _planetsCard(),
          const SizedBox(height: 12),
          _skySignature(sun, moon),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _bigThree({required Widget circle, required String caption, bool dim = false, double phase = 0}) {
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: const Color(0xFF080010),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 6))],
          ),
          child: Center(
            child: AnimatedBuilder(
              animation: _shimmer,
              child: circle,
              builder: (context, inner) {
                final t = _glowLevel(phase);
                return Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: dim
                        ? null
                        : [BoxShadow(color: _gold.withOpacity(0.42 + 0.26 * t), blurRadius: 13 + 5 * t, spreadRadius: 3)],
                  ),
                  child: inner,
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          caption,
          style: delphiBodyStyle.copyWith(fontSize: 12, height: 1.45, color: dim ? Colors.white38 : Colors.white),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _glyph(String sign) => Padding(
        padding: const EdgeInsets.all(9),
        child: Image.asset(_signImagePath(sign), color: _gold, colorBlendMode: BlendMode.srcIn),
      );

  Widget _planetsCard() {
    final entries = [
      for (final name in chartBodies.keys)
        if (_bodies.containsKey(name)) MapEntry(name, _bodies[name]!),
    ];
    final half = (entries.length / 2).ceil();

    Widget row(MapEntry<String, BodyPosition> e) {
      final p = e.value;
      final symbol = _planetSymbols[e.key] ?? '';
      // ︎ asks iOS for the plain text symbol, not a colored emoji.
      final symbolText = e.key == 'Sun' || e.key == 'Moon' ? symbol : '$symbol︎';
      final signText = p.isAmbiguous ? '${p.fromSign}/${p.toSign}' : '${_signSymbols[p.sign] ?? ''}︎ ${p.sign}';
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$symbolText ${e.key}', style: delphiBodyStyle.copyWith(fontSize: 12, color: Colors.white70)),
            Row(children: [
              Text('${p.approximate ? '≈' : ''}${formatDegreeInSign(p.longitude)}',
                  style: delphiBodyStyle.copyWith(fontSize: 11, color: Colors.white38)),
              const SizedBox(width: 4),
              Flexible(child: Text(signText, style: delphiBodyStyle.copyWith(fontSize: 11, color: _gold))),
            ]),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(color: _purple.withOpacity(0.6), borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Planets', style: delphiBodyItalicStyle.copyWith(color: _gold, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: entries.take(half).map(row).toList())),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: entries.skip(half).map(row).toList())),
            ],
          ),
        ],
      ),
    );
  }

  /// Short readings for Sun, Moon and Rising. When a sign is uncertain (no
  /// birth time and it changed sign that day), both possibilities are shown.
  Widget _skySignature(BodyPosition sun, BodyPosition moon) {
    final sections = <(String, String)>[];
    void add(String body, BodyPosition p, Map<String, String> texts) {
      if (p.isAmbiguous) {
        for (final sign in [p.fromSign!, p.toSign!]) {
          final t = texts[sign];
          if (t != null) sections.add(('If your $body is in $sign', t));
        }
      } else {
        final t = texts[p.sign];
        if (t != null) sections.add(('$body in ${p.sign}', t));
      }
    }

    add('Sun', sun, _sunSignText);
    add('Moon', moon, _moonSignText);
    final rising = _rising;
    if (rising != null && _risingSignText[rising.sign] != null) {
      sections.add(('${rising.sign} Rising', _risingSignText[rising.sign]!));
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _purple.withOpacity(0.35), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your Sky Signature', style: delphiBodyItalicStyle.copyWith(color: _gold, fontSize: 14)),
          for (final (title, text) in sections) ...[
            const SizedBox(height: 12),
            Text(title, style: delphiBodyStyle.copyWith(fontSize: 12, color: _gold.withOpacity(0.8))),
            const SizedBox(height: 4),
            Text(text, style: delphiBodyItalicStyle.copyWith(fontSize: 13, color: Colors.white70, height: 1.6)),
          ],
        ],
      ),
    );
  }
}
