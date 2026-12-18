import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _floatingControlsEnabled = false;

  static const Color _accent = Color(0xFF77E4D2);
  static const Color _panel = Color(0xFF111820);

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$feature is part of the next implementation stage.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeader(),
                  const SizedBox(height: 34),
                  _buildGreeting(),
                  const SizedBox(height: 22),
                  _buildRecordCard(),
                  const SizedBox(height: 18),
                  _buildQuickActions(),
                  const SizedBox(height: 28),
                  _buildFloatingCard(),
                  const SizedBox(height: 28),
                  _buildLibraryHeader(),
                  const SizedBox(height: 13),
                  _buildEmptyLibrary(),
                  const SizedBox(height: 24),
                  _buildFooter(),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: _accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.graphic_eq_rounded, color: _accent, size: 25),
        ),
        const SizedBox(width: 11),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SCREENFLOW', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: 2)),
            Text('CAPTURE YOUR MOMENT', style: TextStyle(color: Color(0xFF84919C), fontSize: 9, letterSpacing: 1.35, fontWeight: FontWeight.w600)),
          ],
        ),
        const Spacer(),
        IconButton(
          onPressed: () => _showComingSoon('Settings'),
          style: IconButton.styleFrom(backgroundColor: _panel, foregroundColor: Colors.white70),
          icon: const Icon(Icons.tune_rounded),
          tooltip: 'Settings',
        ),
      ],
    );
  }

  Widget _buildGreeting() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your screen,', style: TextStyle(color: Colors.white, fontSize: 31, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -1.1)),
        Text('your story.', style: TextStyle(color: _accent, fontSize: 31, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -1.1)),
        SizedBox(height: 10),
        Text('Record smoothly. Capture instantly.', style: TextStyle(color: Color(0xFF9AA6B2), fontSize: 14)),
      ],
    );
  }

  Widget _buildRecordCard() {
    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A3035), Color(0xFF111820), Color(0xFF10151D)],
        ),
        border: Border.all(color: _accent.withValues(alpha: 0.17)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('Screen recording', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: _accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
              child: const Text('READY', style: TextStyle(color: _accent, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
            ),
          ]),
          const SizedBox(height: 7),
          const Text('Capture your apps, gameplay and tutorials.', style: TextStyle(color: Color(0xFF9AA6B2), fontSize: 12)),
          const SizedBox(height: 25),
          Center(
            child: InkWell(
              onTap: () => _showComingSoon('Screen recording'),
              customBorder: const CircleBorder(),
              child: Container(
                width: 102,
                height: 102,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _accent.withValues(alpha: 0.09),
                  border: Border.all(color: _accent.withValues(alpha: 0.35), width: 1.5),
                  boxShadow: [BoxShadow(color: _accent.withValues(alpha: 0.10), blurRadius: 28, spreadRadius: 5)],
                ),
                child: Center(
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(19)),
                    child: const Icon(Icons.fiber_manual_record_rounded, color: Color(0xFF071310), size: 34),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 17),
          const Center(child: Text('TAP TO START RECORDING', style: TextStyle(color: Color(0xFFB7C5C9), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.3))),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(children: [
      Expanded(child: _ActionTile(icon: Icons.camera_alt_rounded, title: 'Screenshot', subtitle: 'Capture screen', onTap: () => _showComingSoon('Screenshot capture'))),
      const SizedBox(width: 12),
      Expanded(child: _ActionTile(icon: Icons.video_library_rounded, title: 'Recordings', subtitle: 'Your media', onTap: () => _showComingSoon('Media library'))),
    ]);
  }

  Widget _buildFloatingCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(21), border: Border.all(color: Colors.white.withValues(alpha: 0.055))),
      child: Row(children: [
        Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(color: _accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.bubble_chart_rounded, color: _accent),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Floating controls', style: TextStyle(fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text('Quick access from any screen', style: TextStyle(color: Color(0xFF8E9AA5), fontSize: 11)),
        ])),
        Switch.adaptive(
          value: _floatingControlsEnabled,
          activeTrackColor: _accent,
          onChanged: (value) {
            setState(() => _floatingControlsEnabled = value);
            _showComingSoon('Android floating controls');
          },
        ),
      ]),
    );
  }

  Widget _buildLibraryHeader() {
    return const Row(children: [
      Text('Your library', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      Spacer(),
      Text('RECENT', style: TextStyle(color: Color(0xFF84919C), fontSize: 9, letterSpacing: 1.2)),
    ]);
  }

  Widget _buildEmptyLibrary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 18),
      decoration: BoxDecoration(color: const Color(0xFF0E141B), borderRadius: BorderRadius.circular(19), border: Border.all(color: Colors.white.withValues(alpha: 0.06))),
      child: const Column(children: [
        Icon(Icons.perm_media_outlined, color: Color(0xFF71808C), size: 29),
        SizedBox(height: 9),
        Text('Nothing captured yet', style: TextStyle(fontWeight: FontWeight.w600)),
        SizedBox(height: 4),
        Text('Your screenshots and recordings will appear here.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF84919C), fontSize: 11)),
      ]),
    );
  }

  Widget _buildFooter() {
    return const Center(child: Text('MADE FOR EVERY MOMENT', style: TextStyle(color: Color(0xFF65717C), fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w600)));
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF111820),
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: const Color(0xFF77E4D2), size: 22),
            const SizedBox(height: 15),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: Color(0xFF84919C), fontSize: 10)),
          ]),
        ),
      ),
    );
  }
}
