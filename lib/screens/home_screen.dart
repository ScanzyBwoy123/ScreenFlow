import 'dart:async';

import 'package:flutter/material.dart';

import '../services/recording_service.dart';
import 'settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color _accent = Color(0xFF77E4D2);
  static const Color _panel = Color(0xFF111820);

  StreamSubscription<Map<String, dynamic>>? _recordingSubscription;
  String _recordingState = 'idle';
  String _statusMessage = 'Ready when you are.';
  bool _microphoneEnabled = true;
  bool _busy = false;
  List<Map<String, dynamic>> _recordings = [];
  bool _loadingLibrary = false;
  bool _floatingControlsEnabled = false;

  bool get _isRecording => _recordingState == 'recording';
  bool get _isPaused => _recordingState == 'paused';

  @override
  void initState() {
    super.initState();
    _loadRecordings();
    _loadSavedPreferences();
    _recordingSubscription = RecordingService.events.listen(
      _handleRecordingEvent,
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _recordingState = 'idle';
          _statusMessage = 'Recording connection error: $error';
          _busy = false;
        });
      },
    );
  }

  @override
  void dispose() {
    _recordingSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadSavedPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _microphoneEnabled = preferences.getBool('sf_microphone') ?? true;
      _floatingControlsEnabled = preferences.getBool('sf_floating_controls') ?? false;
    });
  }

  void _handleRecordingEvent(Map<String, dynamic> event) {
    if (!mounted) return;
    final state = event['state'] as String? ?? 'idle';
    final message = event['message'] as String? ?? '';
    setState(() {
      if (state == 'recording' || state == 'paused' || state == 'stopped' || state == 'error') {
        _recordingState = state == 'stopped' || state == 'error' ? 'idle' : state;
      }
      _statusMessage = message;
      _busy = false;
    });
    if (state == 'stopped' || state == 'screenshot_saved') _loadRecordings();
  }

  Future<void> _loadRecordings() async {
    if (_loadingLibrary) return;
    setState(() => _loadingLibrary = true);
    try {
      final items = await RecordingService.getRecordings();
      if (mounted) setState(() => _recordings = items);
    } catch (error) {
      _showMessage('Could not load recordings: $error');
    } finally {
      if (mounted) setState(() => _loadingLibrary = false);
    }
  }

  String _formatDuration(dynamic value) {
    final seconds = ((value as num?) ?? 0).toInt() ~/ 1000;
    final minutes = seconds ~/ 60;
    return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  String _formatSize(dynamic value) {
    final bytes = ((value as num?) ?? 0).toDouble();
    return bytes >= 1024 * 1024
        ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  Future<void> _deleteRecording(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete recording?'),
        content: Text('Delete ${item['name']} from this device?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final deleted = await RecordingService.deleteRecording(item['uri'] as String);
      if (deleted) {
        _showMessage('Recording deleted.');
        _loadRecordings();
      } else {
        _showMessage('The recording could not be deleted.');
      }
    } catch (error) {
      _showMessage('Delete failed: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _startRecording() async {
    if (_busy || _isRecording || _isPaused) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Waiting for screen-capture permission…';
    });
    try {
      await RecordingService.start(microphone: _microphoneEnabled);
      // Keep controls locked until the native service reports recording or an error.
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _recordingState = 'idle';
        _statusMessage = 'Could not start recording.';
      });
      _showMessage('ScreenFlow could not start: $error');
    }
  }

  Future<void> _togglePause() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_isPaused) {
        await RecordingService.resume();
      } else {
        await RecordingService.pause();
      }
    } catch (error) {
      _showMessage('Recording control failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopRecording() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await RecordingService.stop();
    } catch (error) {
      _showMessage('Could not stop recording: $error');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleFloatingControls() async {
    if (_floatingControlsEnabled) {
      await RecordingService.setFloatingControlsEnabled(false);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('sf_floating_controls', false);
      if (mounted) setState(() => _floatingControlsEnabled = false);
      _showMessage('Floating controls disabled.');
      return;
    }

    final allowed = await RecordingService.canDrawOverlays();
    if (!allowed) {
      await RecordingService.requestOverlayPermission();
      _showMessage('Allow ScreenFlow to display over other apps, then tap Enable again.');
      return;
    }

    await RecordingService.setFloatingControlsEnabled(true);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('sf_floating_controls', true);
    if (mounted) setState(() => _floatingControlsEnabled = true);
    _showMessage('Floating controls enabled. Start a recording to display them.');
  }

  Future<void> _takeScreenshot() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = 'Waiting for screenshot permission…';
    });
    try {
      await RecordingService.captureScreenshot();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Screenshot capture failed: $error');
    }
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
                  _buildLibraryContent(),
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
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())).then((_) => _loadSavedPreferences()),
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
    final active = _isRecording || _isPaused;
    final stateLabel = _isRecording ? 'RECORDING' : _isPaused ? 'PAUSED' : 'READY';
    final stateColor = _isRecording ? const Color(0xFFFF7777) : _accent;

    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A3035), Color(0xFF111820), Color(0xFF10151D)],
        ),
        border: Border.all(color: stateColor.withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('Screen recording', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: stateColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
              child: Text(stateLabel, style: TextStyle(color: stateColor, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
            ),
          ]),
          const SizedBox(height: 7),
          Text(_statusMessage, style: const TextStyle(color: Color(0xFF9AA6B2), fontSize: 12)),
          const SizedBox(height: 20),
          if (!active) ...[
            Center(
              child: InkWell(
                onTap: _busy ? null : _startRecording,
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
                      child: _busy
                          ? const Padding(
                              padding: EdgeInsets.all(17),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF071310)),
                            )
                          : const Icon(Icons.fiber_manual_record_rounded, color: Color(0xFF071310), size: 34),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Center(child: Text('TAP TO START RECORDING', style: TextStyle(color: Color(0xFFB7C5C9), fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.3))),
            const SizedBox(height: 15),
            Row(
              children: [
                const Icon(Icons.mic_none_rounded, color: Color(0xFF9AA6B2), size: 19),
                const SizedBox(width: 8),
                const Expanded(child: Text('Microphone audio', style: TextStyle(color: Color(0xFFB7C5C9), fontSize: 12))),
                Switch.adaptive(
                  value: _microphoneEnabled,
                  activeTrackColor: _accent,
                  onChanged: (value) => setState(() => _microphoneEnabled = value),
                ),
              ],
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ControlButton(
                  icon: _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  label: _isPaused ? 'Resume' : 'Pause',
                  onTap: _togglePause,
                  busy: _busy,
                ),
                const SizedBox(width: 14),
                _ControlButton(
                  icon: Icons.stop_rounded,
                  label: 'Stop',
                  onTap: _stopRecording,
                  busy: _busy,
                  danger: true,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(children: [
      Expanded(child: _ActionTile(icon: Icons.camera_alt_rounded, title: 'Screenshot', subtitle: 'Capture screen', onTap: _takeScreenshot)),
      const SizedBox(width: 12),
      Expanded(child: _ActionTile(icon: Icons.video_library_rounded, title: 'Recordings', subtitle: 'Your media', onTap: _loadRecordings)),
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
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Floating controls', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(_floatingControlsEnabled ? 'Ready to appear during recording' : 'Movable controls over other apps', style: const TextStyle(color: Color(0xFF8E9AA5), fontSize: 11)),
        ])),
        TextButton(
          onPressed: _toggleFloatingControls,
          child: Text(_floatingControlsEnabled ? 'Disable' : 'Enable', style: const TextStyle(color: _accent, fontWeight: FontWeight.w700)),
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

  Widget _buildLibraryContent() {
    if (_loadingLibrary && _recordings.isEmpty) {
      return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: _accent)));
    }
    if (_recordings.isEmpty) return _buildEmptyLibrary();
    return Column(children: _recordings.map(_buildRecordingTile).toList());
  }

  Widget _buildRecordingTile(Map<String, dynamic> item) {
    final uri = item['uri'] as String;
    final isImage = item['type'] == 'image';
    final subtitle = isImage
        ? 'Screenshot  ·  ${_formatSize(item['size'])}'
        : '${_formatDuration(item['duration'])}  ·  ${_formatSize(item['size'])}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(17)),
      child: ListTile(
        leading: Container(width: 48, height: 48, decoration: BoxDecoration(color: _accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(13)), child: Icon(isImage ? Icons.image_rounded : Icons.play_circle_fill_rounded, color: _accent, size: 29)),
        title: Text(item['name'] as String? ?? 'ScreenFlow recording', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: const TextStyle(color: Color(0xFF84919C), fontSize: 10)),
        onTap: () async {
          try { await RecordingService.openRecording(uri); } catch (error) { _showMessage('Could not open video: $error'); }
        },
        trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFF84919C)), onPressed: () => _deleteRecording(item)),
      ),
    );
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
        Text('Your ScreenFlow videos and screenshots will appear here.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF84919C), fontSize: 11)),
      ]),
    );
  }

  Widget _buildFooter() {
    return const Center(child: Text('MADE FOR EVERY MOMENT', style: TextStyle(color: Color(0xFF65717C), fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w600)));
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.busy,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool busy;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFFF7777) : const Color(0xFF77E4D2);
    return FilledButton.tonalIcon(
      onPressed: busy ? null : onTap,
      icon: Icon(icon, color: color),
      label: Text(label),
      style: FilledButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: color.withValues(alpha: 0.12),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    );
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
