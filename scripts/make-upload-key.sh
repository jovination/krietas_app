#!/usr/bin/env bash
# Makes the key that signs uploads to Google Play, and android/key.properties for the build.
# You choose the password; it isn't shown. Keep a copy of the key and the password somewhere safe.
#
#   scripts/make-upload-key.sh [where-to-put-the-key.jks]
set -euo pipefail
umask 077

root=$(cd "$(dirname "$0")/.." && pwd)
key="${1:-$HOME/krietas-upload-key.jks}"
case "$key" in /*) ;; *) key="$PWD/$key" ;; esac
settings="$root/android/key.properties"

for file in "$key" "$settings"; do
  [ ! -e "$file" ] || { echo "Already there, nothing changed: $file"; exit 1; }
done
case "$key" in
  "$root"/*) echo "Keep the key outside the project: its repository is public."; exit 1 ;;
esac

tool=$(command -v keytool || true)
"$tool" -help >/dev/null 2>&1 ||
  tool="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
"$tool" -help >/dev/null 2>&1 || { echo "keytool is missing. Install Android Studio or Java."; exit 1; }

read -rsp "Password for the new key (at least 12 letters or digits): " pass; echo
[[ "$pass" =~ ^[A-Za-z0-9]{12,}$ ]] || { echo "Use at least 12 letters or digits, nothing else."; exit 1; }
read -rsp "Once more: " again; echo
[ "$pass" = "$again" ] || { echo "The two passwords differ."; exit 1; }

KEY_PASS="$pass" "$tool" -genkeypair -keystore "$key" -storetype PKCS12 -alias upload \
  -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Krietas" \
  -storepass:env KEY_PASS -keypass:env KEY_PASS

printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=upload\nkeyPassword=%s\n' \
  "$key" "$pass" "$pass" > "$settings"
echo "Made $key and $settings"
