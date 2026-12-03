#!/usr/bin/env bash
# Android release 서명 설정
#  - GitHub Secrets의 키스토어를 android/app/upload-keystore.jks 로 복원
#  - android/key.properties 작성
#  - flutter create 가 만든 android/app/build.gradle.kts 끝에 release 서명 설정 추가
# Secret이 없으면(예: 포크에서 온 PR) 디버그 키로 서명하도록 그냥 넘어간다.
set -euo pipefail

GRADLE="android/app/build.gradle.kts"

if [ -z "${ANDROID_KEYSTORE_BASE64:-}" ]; then
  echo "::warning::서명 Secret(KEYSTORE_BASE64)이 없어 디버그 키로 서명합니다. README의 '3. Android 서명 설정'을 확인하세요."
  exit 0
fi

for v in ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
  if [ -z "${!v:-}" ]; then
    echo "::error::GitHub Secret '${v#ANDROID_}' 가 비어 있습니다."
    exit 1
  fi
done

if [ ! -f "$GRADLE" ]; then
  echo "::error::$GRADLE 이 없습니다. 'flutter create' 단계를 확인하세요."
  exit 1
fi

# 1) 키스토어 복원 (줄바꿈·공백 제거 후 디코딩)
printf '%s' "$ANDROID_KEYSTORE_BASE64" | tr -d '\r\n ' | base64 --decode > android/app/upload-keystore.jks

# 2) key.properties
cat > android/key.properties <<EOF
storePassword=$ANDROID_KEYSTORE_PASSWORD
keyPassword=$ANDROID_KEY_PASSWORD
keyAlias=$ANDROID_KEY_ALIAS
storeFile=upload-keystore.jks
EOF

# 3) build.gradle.kts 에 release 서명 추가 (한 번만)
#    .kts 안에서 'java.util...'로 쓰면 'java'가 Gradle 설정으로 해석되므로
#    파일 맨 위에 import 를 넣고 Properties() 로 사용
if ! grep -q "^import java.util.Properties" "$GRADLE"; then
  { echo "import java.util.Properties"; cat "$GRADLE"; } > "$GRADLE.tmp"
  mv "$GRADLE.tmp" "$GRADLE"
fi

if ! grep -q "parkingSaver release signing" "$GRADLE"; then
  cat >> "$GRADLE" <<'EOF'

// ===== parkingSaver release signing (GitHub Actions에서 자동 추가) =====
val parkingKeyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    signingConfigs {
        create("release") {
            keyAlias = parkingKeyProps.getProperty("keyAlias")
            keyPassword = parkingKeyProps.getProperty("keyPassword")
            storeFile = parkingKeyProps.getProperty("storeFile")?.let { file(it) }
            storePassword = parkingKeyProps.getProperty("storePassword")
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
EOF
fi

echo "Android release 서명 설정 완료 (alias: $ANDROID_KEY_ALIAS)"
