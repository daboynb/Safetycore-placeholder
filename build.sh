#!/bin/sh
# Needs ANDROID_HOME and a JDK. On Windows, run it from Git Bash.
# Signs with the debug key unless KEYSTORE_FILE and KEYSTORE_PASSWORD are set.
set -eu
cd "$(dirname "$0")"

apk=Safetycore-placeholder.apk
keystore=${KEYSTORE_FILE:-$HOME/.android/debug.keystore}
export KEYSTORE_PASSWORD="${KEYSTORE_PASSWORD:-android}"
# Latest stable versions only: previews have a suffix, such as android-37.2-beta2.
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | grep -E '/[0-9.]+$' | sort -V | tail -n 1)
platform=$(ls -d "$ANDROID_HOME"/platforms/android-* | grep -E '/android-[0-9.]+$' | sort -V | tail -n 1)

# CI runners have no debug key, so create the one Android Studio would.
if [ -z "${KEYSTORE_FILE:-}" ] && [ ! -f "$keystore" ]; then
    mkdir -p "$(dirname "$keystore")"
    keytool -genkeypair -keystore "$keystore" -storepass android -alias androiddebugkey \
        -keyalg RSA -keysize 2048 -validity 10950 -dname "CN=Android Debug,O=Android,C=US"
fi

"$tools/aapt2" link -I "$platform/android.jar" --manifest AndroidManifest.xml -o unaligned.apk
"$tools/zipalign" -f 4 unaligned.apk "$apk"
rm unaligned.apk
# The jar, because the apksigner wrapper is a .bat on Windows.
java -jar "$tools/lib/apksigner.jar" sign --v4-signing-enabled false \
    --ks "$keystore" --ks-pass env:KEYSTORE_PASSWORD "$apk"

# Fail if a dependency or any code ever finds its way back in.
contents=$(unzip -l "$apk")
if echo "$contents" | grep -E '\.(dex|so)$'; then
    echo "error: $apk contains code" >&2
    exit 1
fi
java -jar "$tools/lib/apksigner.jar" verify --print-certs "$apk"
ls -l "$apk"
