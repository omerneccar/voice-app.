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
import android.view.View;
import android.view.WindowManager;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

public class VoiceService extends Service {

    private static final String CH = "voice_channel";
    private SpeechRecognizer recognizer;
    private Intent recIntent;
    private boolean listening = false;
    private View overlay;
    private Notification.Builder nb;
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
    public IBinder onBind(Intent intent) {
        return null;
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
          .setContentText("قل أمرك، مثال: واتساب")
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
                updateNote("سمعت: " + r.get(0));
                boolean ok = false;
                for (String c : r) {
                    if (handle(c)) {
                        ok = true;
                        break;
                    }
                }
                if (!ok) {
                    updateNote("ما فهمت: " + r.get(0));
                }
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

        recIntent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        recIntent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
            RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        recIntent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA");
        recIntent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5);

        recognizer = SpeechRecognizer.createSpeechRecognizer(this);
        recognizer.setRecognitionListener(listener);
        recognizer.startListening(recIntent);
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
    public void onDestroy() {
        listening = false;
        handler.removeCallbacksAndMessages(null);
        if (recognizer != null) {
            recognizer.destroy();
            recognizer = null;
        }
        removeOverlay();
        super.onDestroy();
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

        if (n.contains("قفل") || n.contains("اقفل")
                || ((n.contains("اطف") || n.contains("سكر"))
                    && (n.contains("شاشه") || n.contains("جوال")))) {
            say("قفل الجوال وإطفاء الشاشة نضيفهم في الخطوة الجاية");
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
        } catch (Exception e) {
            say("تعذر فتح المنبه");
        }
    }

    private boolean openApp(String n) {
        if (n.length() < 2) {
            return false;
        }

        if (n.contains("اعدادات") || n.contains("settings")) {
            go(new Intent(Settings.ACTION_SETTINGS));
            return true;
        }
        if (n.contains("كاميرا") || n.contains("camera")) {
            try {
                go(new Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA));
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
                        go(in);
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
                        return true;
                    }
                }
            }
        }
        return false;
    }

    private void say(String s) {
        Toast.makeText(this, s, Toast.LENGTH_SHORT).show();
        updateNote(s);
    }
}
