import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      microphone = p.getBool('sf_microphone') ?? true;
      showTouch = p.getBool('sf_show_touch') ?? false;
      quality = p.getString('sf_quality') ?? '1080p';
      frameRate = p.getInt('sf_frame_rate') ?? 30;
      loaded = true;
    });
  }

  Future<void> _save(String key, Object value) async {
    final p = await SharedPreferences.getInstance();
    if (value is bool) await p.setBool(key, value);
    if (value is String) await p.setString(key, value);
    if (value is int) await p.setInt(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: !loaded
          ? const Center(child: CircularProgressIndicator(color: accent))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('RECORDING', style: TextStyle(color: accent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: microphone,
                  activeTrackColor: accent,
                  title: const Text('Microphone audio'),
                  subtitle: const Text('Include microphone sound in recordings'),
                  onChanged: (v) { setState(() => microphone = v); _save('sf_microphone', v); },
                ),
                ListTile(
                  title: const Text('Video resolution'),
                  subtitle: const Text('Preferred recording quality'),
                  trailing: DropdownButton<String>(
                    value: quality,
                    items: const ['720p', '1080p'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: (v) { if (v != null) { setState(() => quality = v); _save('sf_quality', v); } },
                  ),
                ),
                ListTile(
                  title: const Text('Frame rate'),
                  subtitle: const Text('Preferred frames per second'),
                  trailing: DropdownButton<int>(
                    value: frameRate,
                    items: const [24, 30, 60].map((v) => DropdownMenuItem(value: v, child: Text('$v FPS'))).toList(),
                    onChanged: (v) { if (v != null) { setState(() => frameRate = v); _save('sf_frame_rate', v); } },
                  ),
                ),
                const Divider(height: 32),
                const Text('DISPLAY', style: TextStyle(color: accent, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                SwitchListTile(
                  value: showTouch,
                  activeTrackColor: accent,
                  title: const Text('Show touch indicators'),
                  subtitle: const Text('Save this preference for future recording integration'),
                  onChanged: (v) { setState(() => showTouch = v); _save('sf_show_touch', v); },
                ),
              ],
            ),
    );
  }
}
