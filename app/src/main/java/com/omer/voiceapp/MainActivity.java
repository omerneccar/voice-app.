package com.omer.voiceapp;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.hardware.camera2.CameraManager;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.AlarmClock;
import android.provider.MediaStore;
import android.provider.Settings;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.view.Gravity;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

public class MainActivity extends Activity {

    private TextView status;
    private TextView result;
    private Button btn;
    private SpeechRecognizer recognizer;
    private Intent recIntent;
    private boolean listening = false;
    private final Handler handler = new Handler(Looper.getMainLooper());

    private final String[] VERBS = {
        "افتحلي", "افتحي", "افتح", "فتح", "شغلي", "شغل",
        "روح", "ادخل", "ابي", "ابغي"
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
    protected void onCreate(Bundle b) {
        super.onCreate(b);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setPadding(40, 40, 40, 40);

        status = new TextView(this);
        status.setTextSize(20);
        status.setGravity(Gravity.CENTER);
        status.setText("اضغط الزر مرة وحدة وبعدها قل أوامرك\nمثال: واتساب\nاتصل 0501234567\nشغل الكشاف\nمنبه الساعة 7");

        result = new TextView(this);
        result.setTextSize(18);
        result.setGravity(Gravity.CENTER);
        result.setPadding(0, 40, 0, 40);

        btn = new Button(this);
        btn.setText("🎤 ابدأ الاستماع");
        btn.setTextSize(24);
        btn.setOnClickListener(v -> {
            if (listening) {
                stopListening();
            } else {
                startListening();
            }
        });

        root.addView(status);
        root.addView(result);
        root.addView(btn);
        setContentView(root);

        requestPermissions(new String[]{
            Manifest.permission.CALL_PHONE,
            Manifest.permission.RECORD_AUDIO}, 1);
    }

    private final RecognitionListener listener = new RecognitionListener() {
        @Override public void onReadyForSpeech(Bundle p) {
            status.setText("🎤 أسمعك... قل أمرك");
        }
        @Override public void onBeginningOfSpeech() {}
        @Override public void onRmsChanged(float v) {}
        @Override public void onBufferReceived(byte[] buf) {}
        @Override public void onEndOfSpeech() {}
        @Override public void onPartialResults(Bundle p) {}
        @Override public void onEvent(int t, Bundle p) {}

        @Override public void onError(int error) {
            if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                say("اسمح للتطبيق باستخدام الميكروفون");
                stopListening();
                return;
            }
            restart();
        }

        @Override public void onResults(Bundle results) {
            ArrayList<String> r = results.getStringArrayList(
                SpeechRecognizer.RESULTS_RECOGNITION);
            if (r != null && !r.isEmpty()) {
                result.setText("سمعت: " + r.get(0));
                boolean ok = false;
                for (String c : r) {
                    if (handle(c)) {
                        ok = true;
                        break;
                    }
                }
                if (!ok) {
                    say("ما فهمت الأمر: " + r.get(0));
                }
            }
            restart();
        }
    };

    private void startListening() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1);
            say("اسمح بالميكروفون ثم اضغط الزر مرة ثانية");
            return;
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            say("التعرف على الصوت غير متوفر في جوالك");
            return;
        }
        listening = true;
        btn.setText("⏹ إيقاف الاستماع");
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);

        recIntent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        recIntent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
            RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        recIntent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA");
        recIntent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5);

        recognizer = SpeechRecognizer.createSpeechRecognizer(this);
        recognizer.setRecognitionListener(listener);
        recognizer.startListening(recIntent);
    }

    private void stopListening() {
        listening = false;
        handler.removeCallbacksAndMessages(null);
        if (recognizer != null) {
            recognizer.destroy();
            recognizer = null;
        }
        btn.setText("🎤 ابدأ الاستماع");
        status.setText("متوقف. اضغط الزر للاستماع");
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }

    private void restart() {
        if (!listening) return;
        handler.postDelayed(() -> {
            if (listening && recognizer != null) {
                recognizer.cancel();
                recognizer.startListening(recIntent);
            }
        }, 500);
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (listening) stopListening();
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        stopListening();
    }

    private String norm(String s) {
        return s.toLowerCase()
            .replace(" ", "")
            .replace("أ", "ا")
            .replace("إ", "ا")
            .replace("آ", "ا")
            .replace("ة", "ه")
            .replace("ى", "ي");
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

    private boolean handle(String t) {
        String n = norm(t);

        if (n.contains("قفل") || n.contains("اقفل")
                || ((n.contains("اطف") || n.contains("سكر")) && (n.contains("شاشه") || n.contains("جوال")))) {
            say("قفل الجوال وإطفاء الشاشة يحتاجان صلاحية خاصة، نضيفها في الخطوة الجاية");
            return true;
        }

        if (n.contains("كشاف") || n.contains("فلاش")) {
            boolean off = n.contains("اطف") || n.contains("سكر")
                || n.contains("اغلق") || n.contains("وقف");
            torch(!off);
            return true;
        }

        if (n.contains("اتصل")) {
            String num = digits(t);
            if (num.isEmpty()) {
                say("ما سمعت الرقم");
            } else {
                call(num);
            }
            return true;
        }

        if (n.contains("منبه")) {
            alarm(t);
            return true;
        }

        boolean hasVerb = false;
        String rest = n;
        for (String v : VERBS) {
            if (n.startsWith(v)) {
                hasVerb = true;
                rest = n.substring(v.length());
                break;
            }
        }
        int words = t.trim().split("\\s+").length;
        if (hasVerb || words <= 3) {
            return openApp(rest);
        }
        return false;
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
        startActivity(new Intent(Intent.ACTION_CALL, Uri.parse("tel:" + num)));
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
            startActivity(i);
        } catch (Exception e) {
            say("تعذر فتح المنبه");
        }
    }

    private boolean openApp(String n) {
        if (n.length() < 2) {
            return false;
        }

        if (n.contains("اعدادات") || n.contains("settings")) {
            startActivity(new Intent(Settings.ACTION_SETTINGS));
            return true;
        }
        if (n.contains("كاميرا") || n.contains("camera")) {
            try {
                startActivity(new Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA));
            } catch (Exception e) {
                say("تعذر فتح الكاميرا");
            }
            return true;
        }

        PackageManager pm = getPackageManager();

        for (String[] app : APPS) {
            boolean match = false;
            for (String k : app[0].split("\\|")) {
                if (n.contains(norm(k))) {
                    match = true;
                    break;
                }
            }
            if (match) {
                for (int i = 1; i < app.length; i++) {
                    Intent in = pm.getLaunchIntentForPackage(app[i]);
                    if (in != null) {
                        startActivity(in);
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
                        startActivity(in);
                        return true;
                    }
                }
            }
        }
        return false;
    }

    private void say(String s) {
        result.setText(s);
        Toast.makeText(this, s, Toast.LENGTH_SHORT).show();
    }
}
