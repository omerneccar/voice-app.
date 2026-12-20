set -e

mkdir -p app/src/main/res/values
mkdir -p app/src/main/res/xml
mkdir -p app/src/main/java/com/omer/voiceapp

cat > app/src/main/res/values/strings.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="accessibility_description">يسمح لتطبيق الصوت بالرجوع والإغلاق وقفل الجوال وفتح المحادثات بالأوامر الصوتية</string>
</resources>
EOF

cat > app/src/main/res/xml/accessibility_config.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<accessibility-service xmlns:android="http://schemas.android.com/apk/res/android"
    android:description="@string/accessibility_description"
    android:accessibilityEventTypes="typeWindowStateChanged"
    android:accessibilityFeedbackType="feedbackGeneric"
    android:canRetrieveWindowContent="true"
    android:notificationTimeout="100" />
EOF

cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <uses-permission android:name="android.permission.CALL_PHONE" />
    <uses-permission android:name="android.permission.QUERY_ALL_PACKAGES" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MICROPHONE" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW" />

    <application
        android:label="تطبيق الصوت"
        android:theme="@android:style/Theme.DeviceDefault.Light">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <service
            android:name=".VoiceService"
            android:exported="false"
            android:foregroundServiceType="microphone" />

        <service
            android:name=".AssistService"
            android:exported="true"
            android:label="تطبيق الصوت"
            android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE">
            <intent-filter>
                <action android:name="android.accessibilityservice.AccessibilityService" />
            </intent-filter>
            <meta-data
                android:name="android.accessibilityservice"
                android:resource="@xml/accessibility_config" />
        </service>
    </application>
</manifest>
EOF

cat > app/src/main/java/com/omer/voiceapp/AssistService.java << 'EOF'
package com.omer.voiceapp;

import android.accessibilityservice.AccessibilityService;
import android.content.Intent;
import android.graphics.Rect;
import android.os.Build;
import android.util.DisplayMetrics;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.AccessibilityNodeInfo;

import java.util.ArrayList;
import java.util.List;

public class AssistService extends AccessibilityService {

    public static AssistService instance;

    @Override
    protected void onServiceConnected() {
        super.onServiceConnected();
        instance = this;
    }

    @Override
    public boolean onUnbind(Intent intent) {
        instance = null;
        return super.onUnbind(intent);
    }

    @Override
    public void onDestroy() {
        instance = null;
        super.onDestroy();
    }

    @Override
    public void onAccessibilityEvent(AccessibilityEvent event) {
    }

    @Override
    public void onInterrupt() {
    }

    public boolean home() {
        return performGlobalAction(GLOBAL_ACTION_HOME);
    }

    public boolean back() {
        return performGlobalAction(GLOBAL_ACTION_BACK);
    }

    public boolean recents() {
        return performGlobalAction(GLOBAL_ACTION_RECENTS);
    }

    public boolean notifications() {
        return performGlobalAction(GLOBAL_ACTION_NOTIFICATIONS);
    }

    public boolean lockScreen() {
        if (Build.VERSION.SDK_INT >= 28) {
            return performGlobalAction(GLOBAL_ACTION_LOCK_SCREEN);
        }
        return false;
    }

    public String openFirstChat() {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        if (root == null) {
            return "ما قدرت أقرأ الشاشة";
        }
        CharSequence pkg = root.getPackageName();
        if (pkg == null || !pkg.toString().startsWith("com.whatsapp")) {
            return "افتح الواتساب أولاً";
        }
        DisplayMetrics dm = getResources().getDisplayMetrics();
        int w = dm.widthPixels;
        int h = dm.heightPixels;

        List<AccessibilityNodeInfo> rows = new ArrayList<>();
        collect(root, rows, w, h);

        AccessibilityNodeInfo best = null;
        int bestTop = Integer.MAX_VALUE;
        Rect r = new Rect();
        for (AccessibilityNodeInfo n : rows) {
            n.getBoundsInScreen(r);
            if (r.top < bestTop) {
                bestTop = r.top;
                best = n;
            }
        }
        if (best == null) {
            return "ما لقيت قائمة المحادثات، ارجع للشاشة الرئيسية للواتساب";
        }
        boolean ok = best.performAction(AccessibilityNodeInfo.ACTION_CLICK);
        return ok ? "فتحت أول محادثة" : "ما قدرت أفتح المحادثة";
    }

    private void collect(AccessibilityNodeInfo node, List<AccessibilityNodeInfo> out,
                         int w, int h) {
        if (node == null) {
            return;
        }
        if (node.isClickable() && node.isVisibleToUser()) {
            Rect r = new Rect();
            node.getBoundsInScreen(r);
            if (r.width() >= w * 0.8
                    && r.height() >= h * 0.04
                    && r.height() <= h * 0.2
                    && r.top >= h * 0.2) {
                out.add(node);
            }
        }
        for (int i = 0; i < node.getChildCount(); i++) {
            collect(node.getChild(i), out, w, h);
        }
    }

    public String voiceCallInChat() {
        AccessibilityNodeInfo root = getRootInActiveWindow();
        if (root == null) {
            return "ما قدرت أقرأ الشاشة";
        }
        String[] keys = {
            "اتصال صوتي", "مكالمة صوتية", "مكالمه صوتيه",
            "Voice call", "Audio call"
        };
        for (String k : keys) {
            List<AccessibilityNodeInfo> found = root.findAccessibilityNodeInfosByText(k);
            if (found == null) {
                continue;
            }
            for (AccessibilityNodeInfo n : found) {
                AccessibilityNodeInfo c = n;
                while (c != null && !c.isClickable()) {
                    c = c.getParent();
                }
                if (c != null && c.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
                    return "جاري الاتصال";
                }
            }
        }
        return "ما لقيت زر الاتصال في المحادثة";
    }
}
EOF

cat > app/src/main/java/com/omer/voiceapp/MainActivity.java << 'EOF'
package com.omer.voiceapp;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

public class MainActivity extends Activity {

    private TextView info;

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setPadding(40, 40, 40, 40);

        info = new TextView(this);
        info.setTextSize(18);
        info.setGravity(Gravity.CENTER);
        info.setPadding(0, 0, 0, 40);

        Button overlayBtn = new Button(this);
        overlayBtn.setText("1) السماح بالعرض فوق التطبيقات");
        overlayBtn.setTextSize(18);
        overlayBtn.setOnClickListener(v -> {
            Intent i = new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:" + getPackageName()));
            startActivity(i);
        });

        Button accBtn = new Button(this);
        accBtn.setText("2) تفعيل خدمة إمكانية الوصول");
        accBtn.setTextSize(18);
        accBtn.setOnClickListener(v ->
            startActivity(new Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)));

        Button startBtn = new Button(this);
        startBtn.setText("3) 🎤 تشغيل الاستماع بالخلفية");
        startBtn.setTextSize(18);
        startBtn.setOnClickListener(v -> startVoice());

        Button stopBtn = new Button(this);
        stopBtn.setText("⏹ إيقاف الاستماع");
        stopBtn.setTextSize(18);
        stopBtn.setOnClickListener(v -> {
            stopService(new Intent(this, VoiceService.class));
            Toast.makeText(this, "تم الإيقاف", Toast.LENGTH_SHORT).show();
        });

        root.addView(info);
        root.addView(overlayBtn);
        root.addView(accBtn);
        root.addView(startBtn);
        root.addView(stopBtn);
        setContentView(root);

        requestPermissions(new String[]{
            Manifest.permission.RECORD_AUDIO,
            Manifest.permission.CALL_PHONE,
            "android.permission.POST_NOTIFICATIONS"}, 1);
    }

    @Override
    protected void onResume() {
        super.onResume();
        boolean mic = checkSelfPermission(Manifest.permission.RECORD_AUDIO)
            == PackageManager.PERMISSION_GRANTED;
        boolean over = Settings.canDrawOverlays(this);
        boolean acc = AssistService.instance != null;
        info.setText(
            (mic ? "✅" : "❌") + " الميكروفون\n"
            + (over ? "✅" : "❌") + " العرض فوق التطبيقات\n"
            + (acc ? "✅" : "❌") + " خدمة إمكانية الوصول\n\n"
            + "بعد التشغيل اطلع من التطبيق وقل: نجار افتح واتساب");
    }

    private void startVoice() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1);
            Toast.makeText(this, "اسمح بالميكروفون ثم اضغط مرة ثانية",
                Toast.LENGTH_LONG).show();
            return;
        }
        Intent i = new Intent(this, VoiceService.class);
        if (Build.VERSION.SDK_INT >= 26) {
            startForegroundService(i);
        } else {
            startService(i);
        }
        Toast.makeText(this, "بدأ الاستماع، شوف الإشعار", Toast.LENGTH_SHORT).show();
    }
}
EOF

cat > app/src/main/java/com/omer/voiceapp/VoiceService.java << 'EOF'
package com.omer.voiceapp;

import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.content.pm.ServiceInfo;
import android.graphics.PixelFormat;
import android.hardware.camera2.CameraManager;
import android.media.AudioManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.provider.AlarmClock;
import android.provider.MediaStore;
import android.provider.Settings;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.speech.tts.TextToSpeech;
import android.speech.tts.UtteranceProgressListener;
import android.view.View;
import android.view.WindowManager;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class VoiceService extends Service {

    // اسم المساعد. إذا تبي اسم ثاني غيّر الكلمة بين العلامتين فقط
    private static final String WAKE = "نجار";
    private static final long AWAKE_MS = 8000;

    private static final String CH = "voice_channel";
    private SpeechRecognizer recognizer;
    private Intent recIntent;
    private boolean listening = false;
    private long awakeUntil = 0;
    private View overlay;
    private Notification.Builder nb;
    private final Handler handler = new Handler(Looper.getMainLooper());

    private TextToSpeech tts;
    private boolean ttsReady = false;
    private volatile boolean speaking = false;
    private long speakDeadline = 0;

    private AudioManager am;
    private boolean musicWasMuted = false;
    private boolean beepMuted = false;

    private final String[] VERBS = {
        "افتحلي", "افتحي", "افتح", "فتح", "شغلي", "شغل",
        "روح", "ادخل", "دخل", "وديني", "طلعلي",
        "ابي", "ابغي", "ابغى", "بدي"
    };

    private final String[] CLOSE_WORDS = {
        "اغلق", "سكر", "قفل", "اطف", "طفي", "اخرج", "اطلع"
    };

    private final String[][] APPS = {
        {"واتس|whatsapp", "com.whatsapp", "com.whatsapp.w4b"},
        {"يوتيوب|يوتوب|youtube", "com.google.android.youtube"},
        {"فيس|facebook", "com.facebook.katana", "com.facebook.lite"},
        {"انستا|instagram", "com.instagram.android"},
        {"تيلي|تلج|تلغ|telegram", "org.telegram.messenger"},
        {"خرائط|خريط|map", "com.google.android.apps.maps"},
        {"كروم|chrome", "com.android.chrome"},
        {"سناب|snap", "com.snapchat.android"},
        {"تيك|tiktok", "com.zhiliaoapp.musically", "com.ss.android.ugc.trill"},
        {"صور|photo", "com.google.android.apps.photos"}
    };

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }

    @Override
    public void onCreate() {
        super.onCreate();
        tts = new TextToSpeech(this, st -> {
            if (st == TextToSpeech.SUCCESS) {
                int res = tts.setLanguage(Locale.forLanguageTag("ar"));
                ttsReady = (res != TextToSpeech.LANG_MISSING_DATA
                    && res != TextToSpeech.LANG_NOT_SUPPORTED);
                tts.setOnUtteranceProgressListener(new UtteranceProgressListener() {
                    @Override public void onStart(String id) {}
                    @Override public void onDone(String id) {
                        speaking = false;
                    }
                    @Override public void onError(String id) {
                        speaking = false;
                    }
                });
            }
        });
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && "STOP".equals(intent.getAction())) {
            stopSelf();
            return START_NOT_STICKY;
        }
        startForegroundNow();
        addOverlay();
        startListening();
        return START_NOT_STICKY;
    }

    private void startForegroundNow() {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel(
                CH, "الاستماع الصوتي", NotificationManager.IMPORTANCE_LOW);
            getSystemService(NotificationManager.class).createNotificationChannel(ch);
            nb = new Notification.Builder(this, CH);
        } else {
            nb = new Notification.Builder(this);
        }

        Intent stop = new Intent(this, VoiceService.class);
        stop.setAction("STOP");
        PendingIntent pi = PendingIntent.getService(
            this, 0, stop, PendingIntent.FLAG_IMMUTABLE);

        nb.setSmallIcon(android.R.drawable.ic_btn_speak_now)
          .setContentTitle("تطبيق الصوت يستمع")
          .setContentText("قل: " + WAKE + " ثم أمرك. مثال: " + WAKE + " افتح واتساب")
          .setOngoing(true)
          .setOnlyAlertOnce(true)
          .addAction(android.R.drawable.ic_menu_close_clear_cancel, "إيقاف", pi);

        Notification n = nb.build();
        if (Build.VERSION.SDK_INT >= 30) {
            startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE);
        } else {
            startForeground(1, n);
        }
    }

    private void updateNote(String text) {
        try {
            if (nb != null) {
                nb.setContentText(text);
                getSystemService(NotificationManager.class).notify(1, nb.build());
            }
        } catch (Exception e) {
        }
    }

    private void addOverlay() {
        if (Build.VERSION.SDK_INT < 26) return;
        if (!Settings.canDrawOverlays(this)) return;
        try {
            WindowManager wm = (WindowManager) getSystemService(Context.WINDOW_SERVICE);
            overlay = new View(this);
            WindowManager.LayoutParams p = new WindowManager.LayoutParams(
                1, 1,
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
                    | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
                PixelFormat.TRANSLUCENT);
            wm.addView(overlay, p);
        } catch (Exception e) {
            overlay = null;
        }
    }

    private void removeOverlay() {
        try {
            if (overlay != null) {
                WindowManager wm = (WindowManager) getSystemService(Context.WINDOW_SERVICE);
                wm.removeView(overlay);
            }
        } catch (Exception e) {
        }
        overlay = null;
    }

    private final RecognitionListener listener = new RecognitionListener() {
        @Override public void onReadyForSpeech(Bundle p) {}
        @Override public void onBeginningOfSpeech() {}
        @Override public void onRmsChanged(float v) {}
        @Override public void onBufferReceived(byte[] buf) {}
        @Override public void onEndOfSpeech() {}
        @Override public void onPartialResults(Bundle p) {}
        @Override public void onEvent(int t, Bundle p) {}

        @Override public void onError(int error) {
            if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                say("اسمح للتطبيق باستخدام الميكروفون");
                stopSelf();
                return;
            }
            restart();
        }

        @Override public void onResults(Bundle results) {
            ArrayList<String> r = results.getStringArrayList(
                SpeechRecognizer.RESULTS_RECOGNITION);
            if (r != null && !r.isEmpty()) {
                process(r);
            }
            restart();
        }
    };

    private void startListening() {
        if (listening) return;
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            stopSelf();
            return;
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            say("التعرف على الصوت غير متوفر في جوالك");
            stopSelf();
            return;
        }
        listening = true;
        muteBeep(true);

        recIntent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        recIntent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
            RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        recIntent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA");
        recIntent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5);

        recognizer = SpeechRecognizer.createSpeechRecognizer(this);
        recognizer.setRecognitionListener(listener);
        recognizer.startListening(recIntent);
    }

    private boolean isSpeaking() {
        return speaking && System.currentTimeMillis() < speakDeadline;
    }

    private void restart() {
        if (!listening) return;
        handler.postDelayed(() -> {
            if (!listening || recognizer == null) return;
            if (isSpeaking()) {
                restart();
                return;
            }
            recognizer.cancel();
            recognizer.startListening(recIntent);
        }, 500);
    }

    @Override
    public void onDestroy() {
        listening = false;
        muteBeep(false);
        handler.removeCallbacksAndMessages(null);
        if (recognizer != null) {
            recognizer.destroy();
            recognizer = null;
        }
        if (tts != null) {
            tts.stop();
            tts.shutdown();
            tts = null;
        }
        removeOverlay();
        super.onDestroy();
    }

    // ---------- كتم صوت "دنغ" ----------

    private void muteBeep(boolean mute) {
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

    // ---------- أدوات فهم الكلام ----------

    private String norm(String s) {
        return s.toLowerCase()
            .replace(" ", "")
            .replace("أ", "ا")
            .replace("إ", "ا")
            .replace("آ", "ا")
            .replace("ة", "ه")
            .replace("ى", "ي")
            .replace("ؤ", "و")
            .replace("ئ", "ي");
    }

    private int lev(String a, String b) {
        int[] prev = new int[b.length() + 1];
        int[] cur = new int[b.length() + 1];
        for (int j = 0; j <= b.length(); j++) prev[j] = j;
        for (int i = 1; i <= a.length(); i++) {
            cur[0] = i;
            for (int j = 1; j <= b.length(); j++) {
                int cost = a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1;
                cur[j] = Math.min(Math.min(cur[j - 1] + 1, prev[j] + 1),
                    prev[j - 1] + cost);
            }
            int[] tmp = prev;
            prev = cur;
            cur = tmp;
        }
        return prev[b.length()];
    }

    private boolean has(String n, String kw) {
        kw = norm(kw);
        if (n.contains(kw)) return true;
        int k = kw.length();
        if (k < 4) return false;
        for (int len = k - 1; len <= k + 1; len++) {
            for (int i = 0; i + len <= n.length(); i++) {
                if (lev(n.substring(i, i + len), kw) <= 1) return true;
            }
        }
        return false;
    }

    private boolean hasAny(String n, String... kws) {
        for (String k : kws) {
            if (has(n, k)) return true;
        }
        return false;
    }

    private String afterWake(String t) {
        String w = norm(WAKE);
        String[] tk = t.trim().split("\\s+");
        for (int i = 0; i < tk.length && i < 3; i++) {
            String x = norm(tk[i]);
            if (x.isEmpty()) continue;
            if (x.contains(w) || lev(x, w) <= 1) {
                StringBuilder sb = new StringBuilder();
                for (int j = i + 1; j < tk.length; j++) {
                    sb.append(tk[j]).append(' ');
                }
                return sb.toString().trim();
            }
        }
        return null;
    }

    private String digits(String s) {
        StringBuilder sb = new StringBuilder();
        for (char c : s.toCharArray()) {
            if (c >= '0' && c <= '9') {
                sb.append(c);
            } else if (c >= '\u0660' && c <= '\u0669') {
                sb.append((char) ('0' + (c - '\u0660')));
            }
        }
        return sb.toString();
    }

    private boolean mentionsApp(String n) {
        for (String[] app : APPS) {
            for (String k : app[0].split("\\|")) {
                if (has(n, k)) return true;
            }
        }
        return false;
    }

    // ---------- معالجة الكلام ----------

    private void process(ArrayList<String> r) {
        long now = System.currentTimeMillis();
        String heard = r.get(0);

        boolean woke = false;
        boolean emptyWake = false;
        boolean tried = false;

        for (String c : r) {
            String a = afterWake(c);
            if (a == null) continue;
            woke = true;
            if (a.isEmpty()) {
                emptyWake = true;
                continue;
            }
            tried = true;
            if (handle(a)) {
                awakeUntil = 0;
                return;
            }
        }

        if (woke) {
            if (emptyWake && !tried) {
                awakeUntil = now + AWAKE_MS;
                updateNote("🎤 نعم؟ قل أمرك...");
                speak("نعم");
            } else {
                say("ما فهمت: " + heard, "ما فهمت");
            }
            return;
        }

        if (now < awakeUntil) {
            for (String c : r) {
                if (handle(c)) {
                    awakeUntil = 0;
                    return;
                }
            }
            say("ما فهمت: " + heard, "ما فهمت");
            awakeUntil = 0;
            return;
        }

        updateNote("سمعت: " + heard + " (ما قلت " + WAKE + ")");
    }

    private void go(Intent in) {
        in.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        startActivity(in);
    }

    private boolean handle(String t) {
        String n = norm(t);

        if (n.contains("الاستماع") && (n.contains("وقف") || n.contains("ايقاف"))) {
            say("تم إيقاف الاستماع");
            stopSelf();
            return true;
        }

        if (hasAny(n, "كشاف", "فلاش")) {
            boolean off = hasAny(n, "اطف", "طفي", "سكر", "اغلق", "وقف", "اقفل");
            torch(!off);
            return true;
        }

        if (hasAny(n, "اتصل", "كلم", "اتصال")) {
            return doCall(t, n);
        }

        if (hasAny(n, "منبه", "نبهني", "صحيني")) {
            alarm(t);
            return true;
        }

        if (systemCommand(n)) {
            return true;
        }

        if ((has(n, "محادثه") || has(n, "شات") || has(n, "دردشه"))
                && n.contains("اول")) {
            AssistService a = AssistService.instance;
            if (a == null) {
                say("فعّل خدمة إمكانية الوصول من التطبيق أول");
            } else {
                say(a.openFirstChat());
            }
            return true;
        }

        String rest = n;
        for (String v : VERBS) {
            String vn = norm(v);
            if (n.startsWith(vn)) {
                rest = n.substring(vn.length());
                break;
            }
        }
        return openApp(rest);
    }

    private boolean doCall(String t, String n) {
        String num = digits(t);
        if (!num.isEmpty()) {
            call(num);
            return true;
        }
        AssistService a = AssistService.instance;
        if (a == null) {
            say("قل الرقم مع الأمر، أو فعّل خدمة إمكانية الوصول للاتصال داخل واتساب");
            return true;
        }
        if (n.contains("اول")) {
            String r1 = a.openFirstChat();
            say(r1);
            if (r1.startsWith("فتحت")) {
                handler.postDelayed(() -> {
                    AssistService b = AssistService.instance;
                    if (b != null) {
                        say(b.voiceCallInChat());
                    }
                }, 1800);
            }
        } else {
            say(a.voiceCallInChat());
        }
        return true;
    }

    private boolean systemCommand(String n) {
        boolean back = hasAny(n, "ارجع", "رجوع", "للخلف");
        boolean home = hasAny(n, "الرئيسيه", "الهوم");
        boolean recents = hasAny(n, "الاخيره", "الاحدث");
        boolean notif = hasAny(n, "الاشعارات");
        boolean close = hasAny(n, CLOSE_WORDS);
        if (!(back || home || recents || notif || close)) {
            return false;
        }

        AssistService a = AssistService.instance;
        if (a == null) {
            say("فعّل خدمة إمكانية الوصول من التطبيق أول");
            return true;
        }

        if (back) {
            a.back();
            say("رجعت");
        } else if (home) {
            a.home();
            say("الشاشة الرئيسية");
        } else if (recents) {
            a.recents();
            say("التطبيقات الأخيرة");
        } else if (notif) {
            a.notifications();
            say("الإشعارات");
        } else {
            boolean app = mentionsApp(n) || hasAny(n, "التطبيق", "البرنامج");
            boolean device = hasAny(n, "الجوال", "الشاشه", "التلفون", "الهاتف", "الموبايل");
            if (device && !app) {
                if (a.lockScreen()) {
                    say("قفلت الجوال");
                } else {
                    say("جوالك ما يدعم القفل بالصوت");
                }
            } else {
                a.home();
                say("طلعت من التطبيق");
            }
        }
        return true;
    }

    private void torch(boolean on) {
        try {
            CameraManager cm = (CameraManager) getSystemService(Context.CAMERA_SERVICE);
            cm.setTorchMode(cm.getCameraIdList()[0], on);
            say(on ? "تم تشغيل الكشاف" : "تم إطفاء الكشاف");
        } catch (Exception e) {
            say("تعذر تشغيل الكشاف");
        }
    }

    private void call(String num) {
        if (checkSelfPermission(Manifest.permission.CALL_PHONE)
                != PackageManager.PERMISSION_GRANTED) {
            say("اسمح للتطبيق بالاتصال من إعدادات التلفون");
            return;
        }
        say("جاري الاتصال");
        go(new Intent(Intent.ACTION_CALL, Uri.parse("tel:" + num)));
    }

    private void alarm(String t) {
        String d = digits(t);
        Intent i;
        if (d.isEmpty() || d.length() > 2) {
            i = new Intent(AlarmClock.ACTION_SHOW_ALARMS);
        } else {
            int hour = Integer.parseInt(d);
            i = new Intent(AlarmClock.ACTION_SET_ALARM);
            i.putExtra(AlarmClock.EXTRA_HOUR, hour % 24);
            i.putExtra(AlarmClock.EXTRA_MINUTES, 0);
        }
        try {
            go(i);
            say("تمام");
        } catch (Exception e) {
            say("تعذر فتح المنبه");
        }
    }

    private boolean openApp(String n) {
        if (n.length() < 2) {
            return false;
        }

        if (hasAny(n, "اعدادات", "settings")) {
            go(new Intent(Settings.ACTION_SETTINGS));
            say("تمام");
            return true;
        }
        if (hasAny(n, "كاميرا", "camera")) {
            try {
                go(new Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA));
                say("تمام");
            } catch (Exception e) {
                say("تعذر فتح الكاميرا");
            }
            return true;
        }

        PackageManager pm = getPackageManager();

        for (String[] app : APPS) {
            boolean match = false;
            for (String k : app[0].split("\\|")) {
                if (has(n, k)) {
                    match = true;
                    break;
                }
            }
            if (match) {
                for (int i = 1; i < app.length; i++) {
                    Intent in = pm.getLaunchIntentForPackage(app[i]);
                    if (in != null) {
                        go(in);
                        say("تمام");
                        return true;
                    }
                }
            }
        }

        if (n.length() >= 3) {
            List<ApplicationInfo> apps = pm.getInstalledApplications(0);
            for (ApplicationInfo a : apps) {
                String label = norm(pm.getApplicationLabel(a).toString());
                if (label.contains(n)) {
                    Intent in = pm.getLaunchIntentForPackage(a.packageName);
                    if (in != null) {
                        go(in);
                        say("تمام");
                        return true;
                    }
                }
            }
        }
        return false;
    }

    // ---------- الرد بالصوت ----------

    private void speak(String s) {
        if (!ttsReady || tts == null) return;
        speaking = true;
        speakDeadline = System.currentTimeMillis() + 7000;
        Bundle tp = new Bundle();
        tp.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_ALARM);
        tts.speak(s, TextToSpeech.QUEUE_FLUSH, tp, "u" + System.currentTimeMillis());
    }

    private void say(String shown, String spoken) {
        Toast.makeText(this, shown, Toast.LENGTH_SHORT).show();
        updateNote(shown);
        speak(spoken);
    }

    private void say(String s) {
        say(s, s);
    }
}
EOF

echo "files written"
python3 - << 'PY'
import re
p = "app/src/main/AndroidManifest.xml"
s = open(p, encoding="utf-8").read()
s2 = re.sub(r'<service\s+android:name="\.AssistService".*?</service>', '', s, flags=re.S)
open(p, "w", encoding="utf-8").write(s2)
print("accessibility service removed for test")
PY
