#!/usr/bin/env bash
# Script de restauración de emergencia para Sansui Android 14
# Re-habilita de inmediato todos los paquetes que se hayan apagado.
TV_IP="${1:-192.168.1.80}"
echo "Restaurando paquetes en la TV ($TV_IP)..."

PKGS=(
  "com.smartdevice.recordactivation"
  "com.smartdevice.aftersale"
  "com.google.android.feedback"
  "com.android.tv.feedbackconsent"
  "com.android.adservices.api"
  "com.android.ondevicepersonalization.services"
  "com.android.federatedcompute.services"
  "com.smartdevice.recommendation"
  "com.smartdevice.leanbacklauncher.customizer"
  "fusion.android.tv.demo"
  "com.Smartdevice.emanual"
  "com.android.healthconnect.controller"
  "com.android.health.connect.backuprestore"
  "com.google.android.play.games"
  "com.google.android.katniss"
  "com.google.android.marvin.talkback"
)

for pkg in "${PKGS[@]}"; do
  echo "Habilitando: $pkg"
  HOME=/tmp ANDROID_USER_HOME=/tmp/.android adb -s "$TV_IP:5555" shell pm enable "$pkg" 2>/dev/null || true
done

echo "Restableciendo animaciones a 1.0..."
HOME=/tmp ANDROID_USER_HOME=/tmp/.android adb -s "$TV_IP:5555" shell settings put global window_animation_scale 1.0 2>/dev/null || true
HOME=/tmp ANDROID_USER_HOME=/tmp/.android adb -s "$TV_IP:5555" shell settings put global transition_animation_scale 1.0 2>/dev/null || true
HOME=/tmp ANDROID_USER_HOME=/tmp/.android adb -s "$TV_IP:5555" shell settings put global animator_duration_scale 1.0 2>/dev/null || true

echo "¡Restauración completa!"
