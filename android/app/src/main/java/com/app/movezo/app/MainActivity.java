package com.movezo.app;

import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.os.Build;

import androidx.annotation.NonNull;

import java.security.MessageDigest;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private static final String APP_IDENTITY_CHANNEL = "movezo/app_identity";

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        // Google REST APIs with Android-restricted keys require the calling
        // package and its signing-certificate SHA-1 on every request.
        new MethodChannel(
                flutterEngine.getDartExecutor().getBinaryMessenger(),
                APP_IDENTITY_CHANNEL
        ).setMethodCallHandler((call, result) -> {
            if ("androidIdentity".equals(call.method)) {
                try {
                    java.util.Map<String, String> identity = new java.util.HashMap<>();
                    identity.put("package", getPackageName());
                    identity.put("sha1", signingSha1());
                    result.success(identity);
                } catch (Exception error) {
                    result.error("IDENTITY_UNAVAILABLE", error.getMessage(), null);
                }
            } else {
                result.notImplemented();
            }
        });
    }

    private String signingSha1() throws Exception {
        PackageManager manager = getPackageManager();
        Signature[] signatures;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageInfo info = manager.getPackageInfo(
                    getPackageName(), PackageManager.GET_SIGNING_CERTIFICATES);
            signatures = info.signingInfo.hasMultipleSigners()
                    ? info.signingInfo.getApkContentsSigners()
                    : info.signingInfo.getSigningCertificateHistory();
        } else {
            PackageInfo info = manager.getPackageInfo(
                    getPackageName(), PackageManager.GET_SIGNATURES);
            signatures = info.signatures;
        }
        byte[] digest = MessageDigest.getInstance("SHA-1")
                .digest(signatures[0].toByteArray());
        StringBuilder hex = new StringBuilder();
        for (byte value : digest) {
            hex.append(String.format("%02X", value));
        }
        return hex.toString();
    }
}
