import 'package:flutter/material.dart';

import '../../core/theme/puk_huk_theme.dart';
import '../../services/pukhuk_audio_controller.dart';

/// Accessible mute toggle button with minimum `44x44` logical pixel touch target.
class AudioMuteButton extends StatelessWidget {
  final PukHukAudioController controller;

  const AudioMuteButton({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isMuted = controller.isMuted;
        return Semantics(
          button: true,
          label: isMuted ? 'Unmute game audio' : 'Mute game audio',
          child: SizedBox(
            width: 48,
            height: 48,
            child: Material(
              color: const Color(0xD9161A22),
              shape: CircleBorder(
                side: BorderSide(
                  color: isMuted ? PukHukTheme.danger : PukHukTheme.hudBorder,
                  width: 1.5,
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: controller.toggleMute,
                child: Icon(
                  isMuted ? Icons.volume_off : Icons.volume_up,
                  color: isMuted ? PukHukTheme.danger : Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
