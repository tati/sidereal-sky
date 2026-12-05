import 'dart:math' show sin, pi;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/astro_service.dart';
import '../services/birth_info_service.dart';
import '../services/planet_service.dart';
import '../services/sky_note_service.dart';
import '../utils/astro_utils.dart';
import '../widgets/moon_phase_widget.dart';
import '../utils/moon_phase.dart';
import '../theme/delphi_text_styles.dart';
import 'dart:developer';
import '../services/models/ephemeris_data.dart';
import 'birth_chart_screen.dart';
import 'about_sidereal_screen.dart';
import '../widgets/sidereal_explainer.dart';

const _background = Color(0xFF1a0a2e);
const _gold = Color(0xFFDBA54A);

enum _SkyStatus { loading, error, ready }

class AstroDataScreen extends StatefulWidget {
  const AstroDataScreen({super.key});

  @override
  State<AstroDataScreen> createState() => _AstroDataScreenState();
}

class _AstroDataScreenState extends State<AstroDataScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  // "Scroll for the planets" hint: bobs gently until the person scrolls.
  final ScrollController _scroll = ScrollController();
  final GlobalKey _planetsKey = GlobalKey();
  late final AnimationController _bob =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _hasScrolled = false;
  // Slow "breathing" glow on the placeholder moon while the sky loads.
  // Slow shimmer for every gold glow (sign medallions and the Moon's halo).
  // Each glow gets its own phase so they twinkle rather than pulse in unison.
  late final AnimationController _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4800));
  late final AnimationController _breath =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  _SkyStatus _status = _SkyStatus.loading;
  DateTime? _lastFetched;
  String _currentMoonPhase = "";
  double _siderealLongitude = 0;
  double _sunSiderealLon = 0;
  MoonPhase? _phase;
  SkyNote? _note;
  bool _hasChart = false;

  // Mercury through Pluto: sidereal longitudes, filled in one at a time.
  final Map<String, double> _planetLons = {};
  final Set<String> _planetsFailed = {};
  int _planetLoadId = 0;

  Future<void> _fetchData() async {
    if (mounted) setState(() => _status = _SkyStatus.loading);
    if (!_breath.isAnimating) _breath.repeat(reverse: true);
    try {
      final DateTime now = DateTime.now().toUtc();
      final DateTime start = now.subtract(const Duration(minutes: 1));
      final DateTime end = now.add(const Duration(minutes: 1));

      String formatDateTime(DateTime dt) =>
          dt.toIso8601String().split('.').first + 'Z';

      final String startDate = formatDateTime(start);
      final String endDate = formatDateTime(end);
      final String stepSize = "1m";

      log("🌙 Start Date: $startDate");
      log("☀️ End Date: $endDate");
      log("⏱️ Step Size: $stepSize");

      final results = await Future.wait([
        AstroService.fetchAstroData(startDate: startDate, endDate: endDate, stepSize: stepSize, command: '301'),
        AstroService.fetchAstroData(startDate: startDate, endDate: endDate, stepSize: stepSize, command: '10'),
      ]);

      final List<EphemerisData> moonData = AstroService.parseAstroData(results[0]);
      final List<EphemerisData> sunData = AstroService.parseAstroData(results[1]);

      if (moonData.isEmpty) throw Exception("Insufficient Moon data for calculation.");
      if (sunData.isEmpty) throw Exception("Insufficient Sun data for calculation.");

      final moonLongitude = moonData[0].longitude;
      final sunLongitude = sunData[0].longitude;
      log("🌙 moonLongitude: $moonLongitude");
      log("☀️ sunLongitude: $sunLongitude");

      // Exact phase from NASA's full 3D positions: longitude, the Moon's
      // latitude (up to ~5° off the Sun's path), and both distances.
      final phase = MoonPhase.fromEcliptic(
        sunLongitude: sunLongitude,
        moonLongitude: moonLongitude,
        sunLatitude: sunData[0].latitude,
        moonLatitude: moonData[0].latitude,
        sunDistance: sunData[0].range,
        moonDistance: moonData[0].range,
      );
      final String moonPhase = phase.name;

      final double ayanamsa = calculateLahiriAyanamsa(DateTime.now());
      final double siderealMoonLon = adjustToSidereal(moonLongitude, ayanamsa);
      final double siderealSunLon = adjustToSidereal(sunLongitude, ayanamsa);
      final String moonSign = getAstrologySign(siderealMoonLon);
      final String sunSign = getAstrologySign(siderealSunLon);

      if (!mounted) return;
      _breath.stop();
      setState(() {
        _status = _SkyStatus.ready;
        _lastFetched = DateTime.now();
        _currentMoonPhase = moonPhase;
        _phase = phase;
        _siderealLongitude = siderealMoonLon;
        _sunSiderealLon = siderealSunLon;
        _note = SkyNoteService.noteFor(now: DateTime.now(), sunSidereal: siderealSunLon, moonSidereal: siderealMoonLon);
      });
      _loadPlanets();
    } catch (e) {
      log('Error during Fetch: $e');
      _breath.stop();
      if (mounted) setState(() => _status = _SkyStatus.error);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    _bob.repeat(reverse: true);
    _shimmer.repeat();
    _fetchData();
    _checkChart();
  }

  void _onScroll() {
    if (!_hasScrolled && _scroll.offset > 40) {
      _bob.stop();
      setState(() => _hasScrolled = true);
    }
  }

  void _scrollToPlanets() {
    final target = _planetsKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOutCubic,
      alignment: 0.05,
    );
  }

  /// Loads Mercury through Pluto. Uses today's saved positions if we have
  /// them; otherwise asks NASA one planet at a time so each one appears as it
  /// arrives, then saves the full set for the rest of the day.
  Future<void> _loadPlanets() async {
    final loadId = ++_planetLoadId;
    final now = DateTime.now();

    final cached = await PlanetService.loadToday(now);
    if (!mounted || loadId != _planetLoadId) return;
    if (cached != null) {
      setState(() {
        _planetsFailed.clear();
        _planetLons
          ..clear()
          ..addAll(cached);
      });
      return;
    }

    setState(() {
      _planetsFailed.clear();
      _planetLons.clear();
    });

    final utc = now.toUtc();
    for (final entry in planetCommands.entries) {
      final lon = await PlanetService.fetchSiderealLongitude(entry.value, utc);
      if (!mounted || loadId != _planetLoadId) return;
      setState(() {
        if (lon != null) {
          _planetLons[entry.key] = lon;
        } else {
          _planetsFailed.add(entry.key);
        }
      });
    }

    if (_planetLons.length == planetCommands.length) {
      await PlanetService.saveToday(now, Map.of(_planetLons));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _bob.dispose();
    _breath.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  // The Moon moves about half a degree an hour, so refresh when the app comes
  // back to the foreground after a while, or after a failed load.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _status == _SkyStatus.loading) return;
    final last = _lastFetched;
    if (_status == _SkyStatus.error ||
        last == null ||
        DateTime.now().difference(last) > const Duration(minutes: 30)) {
      _fetchData();
    }
  }

  Future<void> _checkChart() async {
    final cache = await BirthInfoService.loadChart();
    if (mounted) setState(() => _hasChart = cache != null);
  }

  String _signImagePath(String sign) {
    const base = 'assets/images/Astrology Signs/';
    const signs = {
      'Aries': 'Aries.png', 'Taurus': 'Taurus.png', 'Gemini': 'Gemini.png',
      'Cancer': 'Cancer.png', 'Leo': 'Leo.png', 'Virgo': 'Virgo.png',
      'Libra': 'Libra.png', 'Scorpio': 'Scorpio.png', 'Sagittarius': 'Sagittarius.png',
      'Capricorn': 'Capricorn.png', 'Aquarius': 'Aquarius.png', 'Pisces': 'Pisces.png',
    };
    return base + (signs[sign] ?? 'Aries.png');
  }

  // Sign glyphs are Image assets — not text — so typography changes don't affect them.
  /// Rebuilds [builder] with a 0→1→0 "breath" value while the sky loads
  /// (held steady when Reduce Motion is on).
  Widget _breathing(Widget Function(double t) builder) {
    if (MediaQuery.of(context).disableAnimations) return builder(0.5);
    return AnimatedBuilder(
      animation: _breath,
      builder: (context, _) => builder(Curves.easeInOut.transform(_breath.value)),
    );
  }

  /// An empty sign circle shown while the Sun and Moon load, so the layout
  /// doesn't jump when the real glyphs arrive.
  Widget _placeholderCircle(String label) {
    return Column(
      children: [
        _bodyLabel(label, scale: 1.15, dim: true),
        const SizedBox(height: 8),
        _breathing(
          (t) => Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: const Color(0xFF080010),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: _gold.withOpacity(0.04 + 0.08 * t), blurRadius: 18, spreadRadius: 2)],
            ),
          ),
        ),
      ],
    );
  }

  /// 0..1 shimmer level for a glow, offset by [phase] (0..1). Steady at the
  /// midpoint when Reduce Motion is on.
  double _glowLevel(double phase) {
    if (MediaQuery.of(context).disableAnimations) return 0.5;
    return 0.5 + 0.5 * sin(2 * pi * (_shimmer.value + phase));
  }

  /// The dark circle with a glowing gold sign glyph, at any size. The glow
  /// gently brightens and dims; [phase] staggers it between medallions.
  Widget _glyphCircle(String sign, double size, {double phase = 0}) {
    final double inner = size * 0.64;
    final glyph = Image.asset(
      _signImagePath(sign),
      color: const Color(0xFFDBA54A),
      colorBlendMode: BlendMode.srcIn,
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF080010),
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Center(
        child: AnimatedBuilder(
          animation: _shimmer,
          child: glyph,
          builder: (context, crisp) {
            final t = _glowLevel(phase);
            return Container(
              width: inner,
              height: inner,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFDBA54A).withOpacity(0.42 + 0.26 * t),
                    blurRadius: size * (0.15 + 0.06 * t),
                    spreadRadius: size * 0.03,
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.all(size * 0.1),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                      child: Image.asset(
                        _signImagePath(sign),
                        color: const Color(0xFFDBA54A).withOpacity(0.6 + 0.3 * t),
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ),
                    crisp!,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// One planet in the "planets today" grid: symbol and name, its sign glyph
  /// (or a spinner while it loads), and its sidereal sign and degree.
  Widget _planetTile(String name) =>
      _bodyTile(name, _planetLons[name], failed: _planetsFailed.contains(name));

  /// "☉ Sun", "☿ Mercury": gold symbol plus the name in the display font.
  Widget _bodyLabel(String name, {double scale = 1, bool dim = false}) {
    return Text.rich(
      TextSpan(children: [
        // ︎ asks iOS for the plain text symbol, not a colored emoji.
        TextSpan(text: '${planetSymbols[name]}︎ ', style: delphiBodyStyle.copyWith(fontSize: 15 * scale, color: _gold.withOpacity(dim ? 0.5 : 1))),
        TextSpan(text: name, style: delphiUtilityStyle.copyWith(fontSize: 17 * scale, color: Colors.white.withOpacity(dim ? 0.5 : 0.8))),
      ]),
      maxLines: 1,
    );
  }

  /// One body: its label, its sign glyph (or a spinner while it loads), and
  /// its sign with the degree within that sign, e.g. "Scorpio 14°38′".
  /// The same style for the Sun, the Moon and every planet.
  Widget _bodyTile(String name, double? lon, {double size = 76, bool failed = false}) {
    final double scale = size / 76;
    Widget circle;
    if (lon != null) {
      // Stagger each body's shimmer (Sun, Moon, Mercury … Pluto).
      const order = ['Sun', 'Moon', 'Mercury', 'Venus', 'Mars', 'Jupiter', 'Saturn', 'Uranus', 'Neptune', 'Pluto'];
      final phase = (order.indexOf(name) * 0.382) % 1.0;
      circle = _glyphCircle(getAstrologySign(lon), size, phase: phase);
    } else {
      circle = Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: Color(0xFF080010), shape: BoxShape.circle),
        child: Center(
          child: failed
              ? Text('–', style: delphiBodyStyle.copyWith(color: Colors.white38))
              : const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: _gold, strokeWidth: 1.5)),
        ),
      );
    }

    return SizedBox(
      width: 108 * (scale > 1 ? 1.25 : 1),
      child: Column(
        children: [
          _bodyLabel(name, scale: scale > 1 ? 1.15 : 1),
          const SizedBox(height: 8),
          circle,
          const SizedBox(height: 8),
          Text(
            lon != null ? getAstrologySign(lon) : (failed ? 'Unavailable' : ' '),
            style: delphiBodyStyle.copyWith(fontSize: 13 * (scale > 1 ? 1.15 : 1), color: lon != null ? Colors.white : Colors.white38),
          ),
          if (lon != null)
            Text(
              formatDegreeInSign(lon),
              style: delphiBodyStyle.copyWith(fontSize: 11 * (scale > 1 ? 1.15 : 1), color: Colors.white38),
            ),
        ],
      ),
    );
  }

  /// Small "The planets" label with a bobbing arrow, shown at the bottom of
  /// the screen until the person scrolls. Tapping it scrolls to the planets.
  Widget _scrollHint() {
    final bool visible = _status == _SkyStatus.ready && !_hasScrolled;
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 400),
        // Content fades into the background behind the hint so it stays legible.
        child: Container(
          height: 84,
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_background.withOpacity(0), _background.withOpacity(0.95), _background],
              stops: const [0, 0.55, 1],
            ),
          ),
          child: Semantics(
            key: const Key('scroll-hint'),
            button: true,
            label: 'Scroll to the planets',
            child: GestureDetector(
              onTap: _scrollToPlanets,
              child: AnimatedBuilder(
                animation: _bob,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, reduceMotion ? 0 : 6 * Curves.easeInOut.transform(_bob.value)),
                  child: child,
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _gold.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('The planets', style: delphiBodyItalicStyle.copyWith(fontSize: 13, color: _gold)),
                      const SizedBox(width: 2),
                      const Icon(Icons.keyboard_arrow_down, color: _gold, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _planetsSection() {
    return Column(
      key: _planetsKey,
      children: [
        Text('The planets today', style: delphiBodyItalicStyle.copyWith(color: _gold, fontSize: 18)),
        const SizedBox(height: 6),
        Container(height: 2, width: 160, color: const Color(0xFF4A148C)),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 24,
          children: [for (final name in planetCommands.keys) _planetTile(name)],
        ),
      ],
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Stack(
          // Fill the screen so content stays centered even while loading.
          fit: StackFit.expand,
          children: [
            RefreshIndicator(
              color: _gold,
              backgroundColor: _background,
              onRefresh: _fetchData,
              child: SingleChildScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height - MediaQuery.of(context).padding.vertical),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 56, 16, 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _header(),
                        const SizedBox(height: 24),
                        if (_status == _SkyStatus.error) _offlineView() else _skyView(),
                        const SizedBox(height: 32),
                        _privacyLink(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: _chartButton(),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _scrollHint(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      children: [
        Text(
          "Sidereal Sky",
          style: delphiLabelStyle.copyWith(
            color: Colors.white,
            shadows: [
              Shadow(color: _gold.withOpacity(0.7), blurRadius: 18),
              Shadow(color: _gold.withOpacity(0.4), blurRadius: 36),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Container(height: 2, width: 220, color: const Color(0xFF4A148C)),
        const SizedBox(height: 8),
        Text(
          "Your eye on the real sky",
          style: delphiBodyItalicStyle.copyWith(fontSize: 13, color: Colors.white38),
        ),
      ],
    );
  }

  Widget _skyView() {
    final bool ready = _status == _SkyStatus.ready;
    return Column(
      children: [
        // The Moon itself, floating on the night sky with a soft gold halo.
        // (The black circles below are badges for signs; this is the real Moon.)
        SizedBox(
          width: 260,
          height: 226,
          child: Center(
            child: ready
                ? AnimatedBuilder(
                    animation: _shimmer,
                    child: MoonPhaseWidget(phase: _phase),
                    builder: (context, moon) {
                      final t = _glowLevel(0.6);
                      return Container(
                        width: 190,
                        height: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: _gold.withOpacity(0.28 + 0.14 * t), blurRadius: 36 + 10 * t, spreadRadius: 2),
                            BoxShadow(color: _gold.withOpacity(0.11 + 0.08 * t), blurRadius: 90, spreadRadius: 10),
                          ],
                        ),
                        child: moon,
                      );
                    },
                  )
                : _breathing(
                    (t) => Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: _gold.withOpacity(0.10 + 0.20 * t), blurRadius: 50, spreadRadius: 4)],
                      ),
                      child: Opacity(
                        opacity: 0.25 + 0.25 * t,
                        child: const MoonPhaseWidget(moonPhase: 'Full Moon'),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          ready && _phase != null ? '$_currentMoonPhase · ${_phase!.percentLit}% lit' : ' ',
          style: delphiBodyItalicStyle.copyWith(fontSize: 15, color: Colors.white60),
        ),
        const SizedBox(height: 40),
        // Sky note of the day
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(32, 38, 32, 28),
              margin: const EdgeInsets.only(top: 18),
              decoration: BoxDecoration(
                color: const Color(0xFF3D1A52).withOpacity(0.80),
                borderRadius: BorderRadius.circular(24),
              ),
              width: double.infinity,
              child: !ready || _note == null
                  ? Text('Reading the sky...', textAlign: TextAlign.center, style: delphiBodyStyle)
                  : Text.rich(
                      key: const Key('sky-note'),
                      TextSpan(children: [
                        TextSpan(text: _note!.headline, style: const TextStyle(color: _gold)),
                        TextSpan(text: _note!.rest),
                      ]),
                      textAlign: TextAlign.center,
                      style: delphiBodyStyle.copyWith(fontSize: 16, color: Colors.white70, height: 1.55),
                    ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple[700],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    DateFormat('MMMM d, y').format(DateTime.now()),
                    style: delphiHeaderStyle.copyWith(fontSize: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (!ready) ...[
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _placeholderCircle('Sun'),
              _placeholderCircle('Moon'),
            ],
          ),
        ],
        if (ready) ...[
          const SizedBox(height: 24),
          // Sun and Moon, in the same style as the planets below, just larger.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _bodyTile('Sun', _sunSiderealLon, size: 100),
              _bodyTile('Moon', _siderealLongitude, size: 100),
            ],
          ),
          const SizedBox(height: 48),
          _planetsSection(),
        ],
        const SizedBox(height: 28),
        _textButton('What is sidereal?', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutSiderealScreen()));
        }),
      ],
    );
  }

  /// Shown when NASA JPL can't be reached: a clear way to retry, plus something
  /// worth reading in the meantime.
  Widget _offlineView() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            decoration: BoxDecoration(
              color: const Color(0xFF3D1A52).withOpacity(0.80),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                const SizedBox(width: 72, height: 72, child: MoonPhaseWidget(moonPhase: 'New Moon')),
                const SizedBox(height: 16),
                Text('The sky is out of reach', style: delphiBodyItalicStyle.copyWith(color: _gold, fontSize: 18), textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Text(
                  'We couldn\'t reach NASA for today\'s planetary positions. '
                  'Check your connection, then try again.',
                  style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white70, height: 1.5),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                _reloadButton(),
              ],
            ),
          ),
          const SizedBox(height: 36),
          Text('While you wait: what is sidereal astrology?', style: delphiBodyItalicStyle.copyWith(fontSize: 18), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Center(child: Container(height: 2, width: 180, color: const Color(0xFF4A148C))),
          const SizedBox(height: 24),
          const SiderealExplainer(),
          const SizedBox(height: 28),
          Center(child: _reloadButton()),
        ],
      ),
    );
  }

  Widget _reloadButton() {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [BoxShadow(color: _gold.withOpacity(0.35), blurRadius: 24, spreadRadius: 2)],
      ),
      child: Material(
        color: _gold,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _fetchData,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            child: Text('Reload the sky', style: delphiBodyStyle.copyWith(color: _background, fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }

  Widget _textButton(String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      child: Text(
        label,
        style: delphiBodyItalicStyle.copyWith(
          fontSize: 14,
          color: _gold,
          decoration: TextDecoration.underline,
          decorationColor: _gold.withOpacity(0.5),
        ),
      ),
    );
  }

  Widget _privacyLink() {
    return GestureDetector(
      onTap: () => launchUrl(Uri.parse('https://www.delphicollective.org/sidereal-sky')),
      child: const Text(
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

  Widget _chartButton() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const BirthChartScreen()));
          _checkChart();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            // Solid so scrolling text doesn't show through the floating button.
            color: Color.alphaBlend(_gold.withOpacity(0.12), _background),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _gold.withOpacity(0.5), width: 1),
          ),
          child: Text(
            _hasChart ? '✦ My Chart' : '✦ Chart',
            style: delphiBodyStyle.copyWith(fontSize: 13, color: _gold, height: 1.0),
          ),
        ),
      ),
    );
  }
}
