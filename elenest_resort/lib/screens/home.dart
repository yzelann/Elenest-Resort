import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Home tab — resort information and room listings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _pink = Color(0xFFD84373);
  static const _green = Color(0xFF2E7D32);

  Map<String, dynamic>? _resortInfo;
  List<Map<String, dynamic>> _rooms = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  /// Fetch resort info and room list from API service.
  Future<void> _loadData() async {
    final info = await ApiService.instance.getResortInfo();
    final rooms = await ApiService.instance.getRooms();
    if (mounted) {
      setState(() {
        _resortInfo = info;
        _rooms = rooms;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _pink));
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: _pink,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Hero section
          _HeroBanner(
            tagline: _resortInfo?['tagline'] as String? ?? '',
            location: _resortInfo?['location'] as String? ?? '',
          ),
          const SizedBox(height: 20),
          // Resort information card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _SectionCard(
              title: 'About Elenest Resort',
              icon: Icons.info_outline,
              child: Text(
                _resortInfo?['description'] as String? ?? '',
                style: const TextStyle(height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Quick contact chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: Icons.phone,
                  label: _resortInfo?['phone'] as String? ?? '',
                ),
                _InfoChip(
                  icon: Icons.email,
                  label: _resortInfo?['email'] as String? ?? '',
                ),
                _InfoChip(
                  icon: Icons.location_on,
                  label: _resortInfo?['location'] as String? ?? '',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Room listings header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.bed, color: _green),
                const SizedBox(width: 8),
                Text(
                  'Room Listings',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: _green,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Room cards
          ..._rooms.map((room) => _RoomCard(room: room)),
        ],
      ),
    );
  }
}

// ── Reusable widgets for the home screen ─────────────────────────────────────

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.tagline, required this.location});

  final String tagline;
  final String location;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF22222B), Color(0xFF3D3D4A)],
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/hero_resort.png'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Colors.black45, BlendMode.darken),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              location.toUpperCase(),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                letterSpacing: 1.5,
              ),
            ),
            const Text(
              'Elenest RESORT',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(tagline, style: const TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xFF2E7D32)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF2E7D32),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: const Color(0xFFD84373)),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      backgroundColor: const Color(0xFFE8F5E9),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room});

  final Map<String, dynamic> room;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.bed, color: Color(0xFFD84373)),
        ),
        title: Text(
          room['name'] as String,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(room['description'] as String, maxLines: 2),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '₱${room['price']}/night',
                  style: const TextStyle(
                    color: Color(0xFFD84373),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Icon(Icons.people, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text('${room['capacity']} guests'),
                const Spacer(),
                const Icon(Icons.star, size: 14, color: Colors.amber),
                Text(' ${room['rating']}'),
              ],
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }
}
