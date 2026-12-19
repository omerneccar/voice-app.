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
import android.provider.AlarmClock;
import android.speech.RecognizerIntent;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import java.util.ArrayList;
import java.util.List;

public class MainActivity extends Activity {

    private static final int REQ_SPEECH = 100;
    private TextView status;

    private final String[][] NAMES = {
        {"واتساب", "whatsapp"}, {"يوتيوب", "youtube"},
        {"كاميرا", "camera"}, {"الكاميرا", "camera"},
        {"فيسبوك", "facebook"}, {"انستقرام", "instagram"},
        {"تيليجرام", "telegram"}, {"الاعدادات", "settings"},
        {"الإعدادات", "settings"}, {"خرائط", "maps"},
        {"كروم", "chrome"}, {"الصور", "photos"}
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
        status.setText("اضغط الزر وقل أمرك\nمثال: افتح واتساب\nاتصل 0501234567\nشغل الكشاف\nمنبه الساعة 7");

        Button btn = new Button(this);
        btn.setText("🎤 تكلم");
        btn.setTextSize(24);
        btn.setOnClickListener(v -> listen());

        root.addView(status);
        root.addView(btn);
        setContentView(root);

        requestPermissions(new String[]{
            Manifest.permission.CALL_PHONE,
            Manifest.permission.RECORD_AUDIO}, 1);
    }

    private void listen() {
        Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
            RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        i.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar-SA");
        try {
            startActivityForResult(i, REQ_SPEECH);
        } catch (Exception e) {
            Toast.makeText(this, "التعرف على الصوت غير متوفر", Toast.LENGTH_LONG).show();
        }
    }

    @Override
    protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req == REQ_SPEECH && res == RESULT_OK && data != null) {
            ArrayList<String> r = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
            if (r != null && !r.isEmpty()) {
                String text = r.get(0);
                status.setText("سمعت: " + text);
                handle(text);
            }
        }
    }

    private void handle(String t) {
        t = t.trim();

        if (t.contains("الكشاف") || t.contains("الفلاش")) {
            boolean off = t.contains("اطف") || t.contains("أطف") || t.contains("سكر");
            torch(!off);
        } else if (t.contains("اتصل")) {
            String num = t.replaceAll("[^0-9]", "");
            if (num.isEmpty()) {
                say("ما سمعت الرقم");
            } else {
                call(num);
            }
        } else if (t.contains("منبه")) {
            alarm(t);
        } else if (t.startsWith("افتح") || t.startsWith("شغل")) {
            int sp = t.indexOf(' ');
            if (sp > 0) {
                openApp(t.substring(sp + 1).trim());
            }
        } else {
            say("ما فهمت الأمر، جرب مرة ثانية");
        }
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
        String digits = t.replaceAll("[^0-9]", "");
        Intent i;
        if (digits.isEmpty()) {
            i = new Intent(AlarmClock.ACTION_SHOW_ALARMS);
        } else {
            int hour = Integer.parseInt(digits);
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

    private void openApp(String name) {
        String search = name.toLowerCase();
        for (String[] n : NAMES) {
            if (name.contains(n[0])) {
                search = n[1];
                break;
            }
        }
        PackageManager pm = getPackageManager();
        List<ApplicationInfo> apps = pm.getInstalledApplications(0);
        for (ApplicationInfo a : apps) {
            String label = pm.getApplicationLabel(a).toString().toLowerCase();
            if (label.contains(search)) {
                Intent i = pm.getLaunchIntentForPackage(a.packageName);
                if (i != null) {
                    startActivity(i);
                    return;
                }
            }
        }
        say("ما لقيت تطبيق: " + name);
    }

    private void say(String s) {
        status.setText(s);
        Toast.makeText(this, s, Toast.LENGTH_SHORT).show();
    }
}
