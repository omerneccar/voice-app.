python3 - << 'PY'
import re
import sys

p = "app/src/main/java/com/omer/voiceapp/VoiceService.java"
s = open(p, encoding="utf-8").read()

def must(keyword, pattern, fn):
    global s
    m = re.search(pattern, s)
    if not m:
        print("PATCH FAILED:", keyword)
        for line in s.splitlines():
            if keyword in line:
                print(repr(line))
        sys.exit(1)
    s = s[:m.start()] + fn(m) + s[m.end():]

MUTE_METHOD = """private void muteBeep(boolean mute) {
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

SPEAK_NEW = """Bundle tp = new Bundle();
        tp.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_ALARM);
        tts.speak(s, TextToSpeech.QUEUE_FLUSH, tp, "u" + System.currentTimeMillis());"""

must("import android.os",
     r"import android\.os\.Build;",
     lambda m: "import android.media.AudioManager;\n" + m.group(0))

must("speakDeadline",
     r"private long speakDeadline = 0;",
     lambda m: m.group(0)
         + "\n    private AudioManager am;"
         + "\n    private boolean musicWasMuted = false;"
         + "\n    private boolean beepMuted = false;")

must("listening",
     r"listening = true;",
     lambda m: m.group(0) + "\n        muteBeep(true);")

must("listening",
     r"listening = false;\s*handler\.removeCallbacksAndMessages\(null\);",
     lambda m: "listening = false;\n        muteBeep(false);\n        handler.removeCallbacksAndMessages(null);")

must("speak(",
     r"private void speak\(String s\) \{",
     lambda m: MUTE_METHOD + m.group(0))

must("tts.speak",
     r'tts\.speak\(s, TextToSpeech\.QUEUE_FLUSH, null, "u" \+ System\.currentTimeMillis\(\)\);',
     lambda m: SPEAK_NEW)

open(p, "w", encoding="utf-8").write(s)
print("patch ok")
PY
