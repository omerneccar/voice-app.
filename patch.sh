python3 - << 'PY'
import sys

p = "app/src/main/java/com/omer/voiceapp/VoiceService.java"
s = open(p, encoding="utf-8").read()

def rep(old, new):
    global s
    if old not in s:
        print("PATCH FAILED, not found:", old)
        sys.exit(1)
    s = s.replace(old, new, 1)

MUTE_METHOD = """    private void muteBeep(boolean mute) {
        try {
            if (am == null) {
                am = (AudioManager) getSystemService(Context.AUDIO_SERVICE);
            }
            if (mute) {
                if (beepMuted) return;
                musicWasMuted = am.isStreamMute(AudioManager.STREAM_MUSIC);
                if (!musicWasMuted) {
                    am.adjustStreamVolume(AudioManager.STREAM_MUSIC,
                        AudioManager.ADJUST_MUTE, 0);
                }
                beepMuted = true;
            } else {
                if (!beepMuted) return;
                if (!musicWasMuted) {
                    am.adjustStreamVolume(AudioManager.STREAM_MUSIC,
                        AudioManager.ADJUST_UNMUTE, 0);
                }
                beepMuted = false;
            }
        } catch (Exception e) {
        }
    }

"""

SPEAK_NEW = """        Bundle tp = new Bundle();
        tp.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_ALARM);
        tts.speak(s, TextToSpeech.QUEUE_FLUSH, tp, "u" + System.currentTimeMillis());
"""

rep("import android.os.Build;\n",
    "import android.media.AudioManager;\nimport android.os.Build;\n")

rep("    private long speakDeadline = 0;\n",
    "    private long speakDeadline = 0;\n"
    "    private AudioManager am;\n"
    "    private boolean musicWasMuted = false;\n"
    "    private boolean beepMuted = false;\n")

rep("        listening = true;\n",
    "        listening = true;\n        muteBeep(true);\n")

rep("        listening = false;\n        handler.removeCallbacksAndMessages(null);\n",
    "        listening = false;\n        muteBeep(false);\n        handler.removeCallbacksAndMessages(null);\n")

rep("    private void speak(String s) {\n",
    MUTE_METHOD + "    private void speak(String s) {\n")

rep('        tts.speak(s, TextToSpeech.QUEUE_FLUSH, null, "u" + System.currentTimeMillis());\n',
    SPEAK_NEW)

open(p, "w", encoding="utf-8").write(s)
print("patch ok")
PY
