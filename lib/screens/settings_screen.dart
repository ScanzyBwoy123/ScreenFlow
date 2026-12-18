import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const accent = Color(0xFF77E4D2);
  bool microphone = true;
  bool showTouch = false;
  String quality = '1080p';
  int frameRate = 30;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('RECORDING', style: TextStyle(color: accent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 12),
          SwitchListTile(
            value: microphone,
            activeTrackColor: accent,
            title: const Text('Microphone audio'),
            subtitle: const Text('Include microphone sound in recordings'),
            onChanged: (v) => setState(() => microphone = v),
          ),
          ListTile(
            title: const Text('Video resolution'),
            subtitle: const Text('Preferred recording quality'),
            trailing: DropdownButton<String>(
              value: quality,
              items: const ['720p', '1080p'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) { if (v != null) setState(() => quality = v); },
            ),
          ),
          ListTile(
            title: const Text('Frame rate'),
            subtitle: const Text('Frames captured per second'),
            trailing: DropdownButton<int>(
              value: frameRate,
              items: const [24, 30, 60].map((v) => DropdownMenuItem(value: v, child: Text('$v FPS'))).toList(),
              onChanged: (v) { if (v != null) setState(() => frameRate = v); },
            ),
          ),
          const Divider(height: 32),
          const Text('DISPLAY', style: TextStyle(color: accent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          SwitchListTile(
            value: showTouch,
            activeTrackColor: accent,
            title: const Text('Show touch indicators'),
            subtitle: const Text('Display touch points in future recordings'),
            onChanged: (v) => setState(() => showTouch = v),
          ),
          const SizedBox(height: 20),
          const Text('Settings are currently applied to this screen only. Recording-engine integration is the next step.', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }
}
