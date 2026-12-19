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

        Button startBtn = new Button(this);
        startBtn.setText("2) 🎤 تشغيل الاستماع بالخلفية");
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
        info.setText(
            (mic ? "✅" : "❌") + " الميكروفون\n"
            + (over ? "✅" : "❌") + " العرض فوق التطبيقات\n\n"
            + "بعد التشغيل اطلع من التطبيق وقل: واتساب، شغل الكشاف، اتصل ...");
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
