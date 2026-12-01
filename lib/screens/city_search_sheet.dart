import 'dart:async';
import 'package:flutter/material.dart';
import '../services/city_search_service.dart';
import '../services/models/birth_city.dart';
import '../theme/delphi_text_styles.dart';

const _background = Color(0xFF1a0a2e);
const _gold = Color(0xFFDBA54A);
const _purple = Color(0xFF3D1A52);

/// Full-screen birth city search. Pops with the chosen [BirthCity].
class CitySearchSheet extends StatefulWidget {
  const CitySearchSheet({super.key});

  static Future<BirthCity?> show(BuildContext context) => Navigator.of(context).push<BirthCity>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const CitySearchSheet()),
      );

  @override
  State<CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<CitySearchSheet> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _queryId = 0;

  List<CitySuggestion> _results = [];
  bool _searching = false;
  String? _error;
  CitySuggestion? _resolving;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => _search(text));
  }

  Future<void> _search(String text) async {
    final id = ++_queryId;
    if (text.trim().isEmpty) {
      setState(() {
        _results = [];
        _searching = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await CitySearch.instance.suggest(text);
      if (!mounted || id != _queryId) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } on CitySearchException catch (e) {
      if (!mounted || id != _queryId) return;
      setState(() {
        _error = e.message;
        _searching = false;
      });
    }
  }

  Future<void> _choose(CitySuggestion s) async {
    setState(() {
      _resolving = s;
      _error = null;
    });
    try {
      final city = await CitySearch.instance.resolve(s);
      if (mounted) Navigator.of(context).pop(city);
    } on CitySearchException catch (e) {
      if (mounted) {
        setState(() {
          _resolving = null;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim();
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white54),
          tooltip: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Birth city', style: delphiBodyItalicStyle.copyWith(color: _gold, fontSize: 18)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('city-search-field'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                cursorColor: _gold,
                style: delphiBodyStyle.copyWith(fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'Search for a city or town',
                  hintStyle: delphiBodyStyle.copyWith(fontSize: 16, color: Colors.white30),
                  prefixIcon: const Icon(Icons.search, color: Colors.white38),
                  suffixIcon: _searching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: _gold, strokeWidth: 1.5)),
                        )
                      : null,
                  filled: true,
                  fillColor: _purple.withOpacity(0.4),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: _gold.withOpacity(0.5)),
                  ),
                ),
                onChanged: (t) {
                  setState(() {}); // refresh empty-state text
                  _onChanged(t);
                },
              ),
              const SizedBox(height: 12),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_error!, style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white70), textAlign: TextAlign.center),
                ),
              Expanded(
                child: _results.isEmpty
                    ? _emptyState(query)
                    : ListView.separated(
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                        itemBuilder: (_, i) {
                          final s = _results[i];
                          final resolving = _resolving == s;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                            title: Text(s.title, style: delphiBodyStyle.copyWith(fontSize: 16)),
                            subtitle: s.subtitle.isEmpty
                                ? null
                                : Text(s.subtitle, style: delphiBodyStyle.copyWith(fontSize: 13, color: Colors.white54)),
                            trailing: resolving
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: _gold, strokeWidth: 1.5))
                                : null,
                            onTap: _resolving == null ? () => _choose(s) : null,
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'City search uses Apple Maps. Your city is saved only on this device.',
                  style: delphiBodyStyle.copyWith(fontSize: 11, color: Colors.white30),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState(String query) {
    final text = query.isEmpty
        ? 'Type the city or town you were born in.'
        : (_searching || _error != null)
            ? ''
            : 'No places found. Try a nearby larger city.';
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Text(text, style: delphiBodyStyle.copyWith(fontSize: 14, color: Colors.white38), textAlign: TextAlign.center),
    );
  }
}
