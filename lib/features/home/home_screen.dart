import 'package:flutter/material.dart';

import 'package:divefriend/app_services.dart';
import 'package:divefriend/core/app_theme.dart';
import 'package:divefriend/core/level_classifier.dart';
import 'package:divefriend/core/widgets/disclaimer_banner.dart';
import 'package:divefriend/core/widgets/ocean_decor.dart';
import 'package:divefriend/core/widgets/state_message.dart';
import 'package:divefriend/data/models/spot.dart';
import 'package:divefriend/features/home/spot_card.dart';
import 'package:divefriend/features/preferences/preference_screen.dart';
import 'package:divefriend/features/spot/spot_detail_screen.dart';
import 'package:divefriend/services/favorite_store.dart';
import 'package:divefriend/services/preference_store.dart';
import 'package:divefriend/services/spot_sync_service.dart';

/// Beranda: daftar spot + pencarian + filter level.
/// Layar ini hanya bicara ke SpotRepository, tidak tahu data berasal dari mana. Saat dibuka pertama
/// kali ia menyinkronkan data spot dari Supabase (satu arah, online ke lokal), dan tombol refresh
/// di bar atas menjalankannya lagi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  final _favoriteStore = FavoriteStore();
  SpotLevel? _selectedLevel;
  late Future<List<Spot>> _spotsFuture;
  SyncResult? _syncResult;
  bool _syncing = false;
  UserPreference? _preference;
  bool _preferenceLoaded = false;
  bool _recommendMode = false;
  Map<String, SpotRecommendation> _recommendations = const {};
  Set<String> _favoriteSpotIds = <String>{};
  bool _favoritesLoaded = false;
  bool _favoritesOnly = false;
  final Set<String> _savingFavorites = <String>{};

  @override
  void initState() {
    super.initState();
    _spotsFuture = _fetchSpots();
    _loadPreference();
    _loadFavorites();
    // Sinkronisasi otomatis hanya sekali per pembukaan aplikasi, kalau sudah pernah hasilnya dipakai ulang.
    final previous = widget.services.sync.lastResult;
    if (previous == null) {
      _syncing = true;
      _runSync();
    } else {
      _syncResult = previous;
    }
  }

  Future<void> _runSync() async {
    final result = await widget.services.sync.sync();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _syncResult = result;
      if (result.isSuccess) _spotsFuture = _fetchSpots();
    });
  }

  void _syncAgain() {
    setState(() {
      _syncing = true;
    });
    _runSync();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Spot>> _fetchSpots() async {
    final preference = _preference;
    if (_recommendMode && preference != null) {
      final all = await widget.services.spots.getSpots(query: _searchController.text);
      final recommendations = recommendSpots(
        spots: all,
        userLevel: preference.level,
        interests: preference.interests,
      );
      _recommendations = {for (final item in recommendations) item.spot.id: item};
      return [for (final item in recommendations) item.spot];
    }
    _recommendations = const {};
    return widget.services.spots.getSpots(
      query: _searchController.text,
      level: _selectedLevel,
    );
  }

  Future<void> _loadPreference() async {
    final user = widget.services.auth.currentUser;
    UserPreference? loaded;
    if (user != null) loaded = await PreferenceStore().load(user.id);
    if (!mounted) return;
    setState(() {
      _preference = loaded;
      _preferenceLoaded = true;
      if (loaded == null) _recommendMode = false;
      if (_recommendMode) _spotsFuture = _fetchSpots();
    });
  }

  Future<void> _loadFavorites() async {
    final user = widget.services.auth.currentUser;
    final loaded = user == null ? <String>{} : await _favoriteStore.load(user.id);
    if (!mounted) return;
    setState(() {
      _favoriteSpotIds = loaded;
      _favoritesLoaded = true;
    });
  }

  Future<void> _toggleFavorite(Spot spot) async {
    final user = widget.services.auth.currentUser;
    if (user == null) return;
    final wasFavorite = _favoriteSpotIds.contains(spot.id);
    final nextFavorites = {..._favoriteSpotIds};
    if (wasFavorite) {
      nextFavorites.remove(spot.id);
    } else {
      nextFavorites.add(spot.id);
    }
    setState(() {
      _favoriteSpotIds = nextFavorites;
      _savingFavorites.add(spot.id);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(wasFavorite ? 'Dihapus dari favorit' : 'Ditambahkan ke favorit'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    try {
      await _favoriteStore.save(user.id, nextFavorites);
      if (mounted) setState(() => _savingFavorites.remove(spot.id));
    } on Exception {
      if (!mounted) return;
      setState(() {
        _favoriteSpotIds = {..._favoriteSpotIds};
        if (wasFavorite) {
          _favoriteSpotIds.add(spot.id);
        } else {
          _favoriteSpotIds.remove(spot.id);
        }
        _savingFavorites.remove(spot.id);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Favorit gagal disimpan. Coba lagi.'), behavior: SnackBarBehavior.floating),
        );
    }
  }

  void _reload() {
    setState(() {
      _spotsFuture = _fetchSpots();
    });
  }

  void _selectAll() {
    setState(() {
      _favoritesOnly = false;
      _selectedLevel = null;
      _recommendMode = false;
      _spotsFuture = _fetchSpots();
    });
  }

  void _selectFavorites() {
    setState(() {
      _favoritesOnly = !_favoritesOnly;
      _selectedLevel = null;
      _recommendMode = false;
      _spotsFuture = _fetchSpots();
    });
  }

  void _selectLevel(SpotLevel level) {
    setState(() {
      _favoritesOnly = false;
      _selectedLevel = _selectedLevel == level ? null : level;
      _recommendMode = false;
      _spotsFuture = _fetchSpots();
    });
  }

  Future<void> _selectRecommend() async {
    if (_recommendMode) {
      setState(() {
        _favoritesOnly = false;
        _recommendMode = false;
        _selectedLevel = null;
        _spotsFuture = _fetchSpots();
      });
      return;
    }
    if (_favoritesOnly) {
      setState(() {
        _favoritesOnly = false;
      });
    }
    if (_preference == null) {
      await _openPreferences();
      return;
    }
    setState(() {
      _favoritesOnly = false;
      _recommendMode = true;
      _selectedLevel = null;
      _spotsFuture = _fetchSpots();
    });
  }

  Future<void> _openPreferences() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PreferenceScreen(services: widget.services),
      ),
    );
    if (!mounted) return;
    await _loadPreference();
    if (!mounted) return;
    if (saved == true && _preference != null) {
      setState(() {
        _favoritesOnly = false;
        _recommendMode = true;
        _selectedLevel = null;
        _spotsFuture = _fetchSpots();
      });
    }
  }

  Future<void> _openDetail(Spot spot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpotDetailScreen(spot: spot, services: widget.services),
      ),
    );
    if (mounted) await _loadFavorites();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<Spot>>(
        future: _spotsFuture,
        builder: (context, snapshot) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            ..._buildResultSlivers(snapshot),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpace.lg)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OceanHeader(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'DiveFriend',
                      style: TextStyle(
                        fontFamily: AppFonts.heading,
                        fontSize: 18,
                        color: AppColors.mint,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sinkronkan data spot',
                    onPressed: _syncing ? null : _syncAgain,
                    style: IconButton.styleFrom(
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white54,
                    ),
                    icon: const Icon(Icons.sync),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              const Text(
                'Ke mana laut membawamu selanjutnya?',
                style: TextStyle(
                  fontFamily: AppFonts.heading,
                  fontSize: 28,
                  height: 1.15,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              TextField(
                controller: _searchController,
                onChanged: (_) => _reload(),
                decoration: const InputDecoration(
                  hintText: 'Cari nama spot atau wilayah',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ],
          ),
        ),
        const DisclaimerBanner(),
        _buildPreferenceNotice(),
        const Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
          child: Text(
            'Filter spot',
            style: TextStyle(fontFamily: AppFonts.heading, fontSize: 20, color: AppColors.navy),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          child: Row(
            children: [
              _buildFilterChip(
                label: 'Semua',
                selected: !_favoritesOnly && !_recommendMode && _selectedLevel == null,
                onSelected: _selectAll,
              ),
              _buildFilterChip(
                label: 'Rekomendasi',
                avatar: const Icon(Icons.auto_awesome, size: 18, color: AppColors.navy),
                selected: !_favoritesOnly && _recommendMode,
                onSelected: _selectRecommend,
              ),
              _buildFilterChip(
                label: 'Favorit',
                selected: _favoritesOnly,
                onSelected: _selectFavorites,
              ),
              for (final level in SpotLevel.values)
                _buildFilterChip(
                  label: level.label,
                  selected: !_favoritesOnly && !_recommendMode && _selectedLevel == level,
                  onSelected: () => _selectLevel(level),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xs),
          child: Text(
            _syncing ? 'Menyinkronkan data spot...' : (_syncResult?.message ?? ''),
            key: const Key('sync_status'),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildPreferenceNotice() {
    final preference = _preference;
    if (!_preferenceLoaded) return const SizedBox.shrink();
    final String message;
    final String actionLabel;
    if (preference == null) {
      message = 'Atur preferensi selammu supaya DiveFriend bisa merekomendasikan spot yang pas '
          'dengan levelmu.';
      actionLabel = 'Isi preferensi';
    } else if (_recommendMode) {
      message = 'Rekomendasi untuk level ${preference.level.label}, disusun otomatis dari '
          'jawaban preferensimu.';
      actionLabel = 'Ubah preferensi';
    } else {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.xs),
      decoration: BoxDecoration(
        color: AppColors.mintSoft,
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.auto_awesome, size: 20, color: AppColors.tealDeep),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  message,
                  textAlign: TextAlign.justify,
                  style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.navy),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: _openPreferences, child: Text(actionLabel)),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
    Widget? avatar,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      child: ChoiceChip(
        avatar: avatar,
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
      ),
    );
  }

  List<Widget> _buildResultSlivers(AsyncSnapshot<List<Spot>> snapshot) {
    if (_favoritesOnly && !_favoritesLoaded) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (snapshot.hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateMessage(
            icon: Icons.error_outline,
            title: 'Gagal memuat spot',
            message: 'Terjadi kesalahan saat mengambil data.',
            actionLabel: 'Coba lagi',
            onAction: _reload,
          ),
        ),
      ];
    }
    final allSpots = snapshot.data ?? const <Spot>[];
    final spots = _favoritesOnly
        ? allSpots.where((spot) => _favoriteSpotIds.contains(spot.id)).toList()
        : allSpots;
    if (spots.isEmpty) {
      final noFavorites =
          _favoritesOnly && !_recommendMode && _selectedLevel == null && _favoriteSpotIds.isEmpty;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StateMessage(
            icon: noFavorites ? Icons.favorite_border : Icons.search_off,
            title: noFavorites ? 'Belum ada spot favorit' : 'Spot tidak ditemukan',
            message: noFavorites
                ? 'Tekan ikon hati pada spot yang kamu suka untuk menyimpannya di sini.'
                : 'Coba kata kunci atau filter level yang lain.',
          ),
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: spots.length,
        itemBuilder: (context, index) {
          final spot = spots[index];
          final recommendation = _recommendations[spot.id];
          return SpotCard(
            spot: spot,
            note: recommendation == null ? null : 'Cocok ${recommendation.percent}%',
            onTap: () => _openDetail(spot),
            isFavorite: _favoriteSpotIds.contains(spot.id),
            onToggleFavorite: widget.services.auth.currentUser == null || _savingFavorites.contains(spot.id)
                ? null
                : () => _toggleFavorite(spot),
          );
        },
      ),
    ];
  }
}
