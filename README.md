# parkingSaver

차량별 주차 위치(층 · 구역 · GPS 좌표 · 고도 · 기압)를 저장하는 Flutter 앱 (Android / iOS)

- 홈 화면: 현재 위치(좌표·고도·기압 실시간), 차량 추가, 등록된 차량 목록
- 주차 위치 저장 화면: **이전 저장 위치 → 현재 위치(실시간) → 현재 예상 층(실시간) → 층 → 구역**
  - 층 버튼(1~5층, B1~B5) + 직접 입력, 예상 층은 회색 버튼으로 실시간 표시
- 차량별 **주차 기록**: 저장할 때마다 누적(차량당 최대 200건), 날짜별로 조회 · 밀어서 삭제
- 홈 화면 위젯(2×1): 위젯마다 차량을 골라 표시, 터치하면 그 차량의 주차 저장 화면
- 빌드: GitHub Actions — **Android는 내 키로 서명**, iOS는 서명 없이

---

## 1. 저장소 만들기

1. GitHub에 **새 저장소**를 만듭니다. (예: `parkingSaver`)
2. 압축을 푼 `parkingSaver/` 폴더 **안의 내용**을 저장소 루트에 올립니다.
   - `.github/` 폴더와 `.gitignore`는 숨김 파일이라 빠지기 쉬우니 꼭 확인하세요.
   - 웹 업로드에서 빠지면 **Add file → Create new file**로 경로(`.github/workflows/build.yml` 등)를 직접 적어 만드세요.
3. 키스토어 파일(`.jks`)은 **절대 저장소에 올리지 마세요.** (`.gitignore`로 막아 두었습니다)

## 2. Android 서명 키(키스토어) 만들기 — Windows PC에서 한 번만

PowerShell에서 실행합니다. (Android Studio에 들어 있는 `keytool` 사용)

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v `
  -keystore "$HOME\parkingSaver-upload.jks" -storetype PKCS12 `
  -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

- 비밀번호를 물으면 **영문+숫자**로 정하세요. (특수문자 `\ : =` 는 피하기)
- 이름·조직 등은 아무 값이나 넣어도 됩니다. 마지막에 `y` 입력.
- PKCS12 방식이라 **키 비밀번호 = 키스토어 비밀번호**입니다.

> ⚠️ **`parkingSaver-upload.jks`와 비밀번호는 꼭 백업하세요.**
> 잃어버리면 이미 설치된 앱에 업데이트를 설치할 수 없습니다(지우고 다시 설치해야 함).
> Play 스토어에 올린 뒤라면 같은 앱으로 업데이트를 낼 수 없습니다.

## 3. Android 서명 설정 (GitHub Secrets)

### 3-1. 키스토어를 텍스트(Base64)로 복사

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\parkingSaver-upload.jks")) | Set-Clipboard
```

클립보드에 긴 문자열이 복사됩니다.

### 3-2. Secrets 등록

저장소 → **Settings → Secrets and variables → Actions → New repository secret** 에서 4개를 등록합니다.
이름은 아래와 **한 글자도 틀리지 않게** 입력하세요. 다르면 오류 없이 디버그 키로 서명됩니다.

| Name | Value |
|---|---|
| `KEYSTORE_BASE64` | 3-1에서 복사한 문자열 (붙여넣기) |
| `KEYSTORE_PASSWORD` | 키스토어 비밀번호 |
| `KEY_ALIAS` | `upload` |
| `KEY_PASSWORD` | 키스토어 비밀번호와 같은 값 |

Secret이 없으면 빌드는 실패하지 않고 **디버그 키로 서명**되며, Actions 로그에 경고가 표시됩니다.

## 4. 빌드하기

- `main` 브랜치에 push하면 자동 빌드, 또는 **Actions → Build parkingSaver → Run workflow**
- 끝나면 실행 기록 아래 **Artifacts → `parkingSaver-builds-번호`** 를 내려받습니다.

| 파일 | 설명 |
|---|---|
| `parkingSaver.apk` | 내 키로 서명된 Android 설치 파일 |
| `parkingSaver.aab` | Play 스토어 업로드용 (같은 키로 서명) |
| `parkingSaver-unsigned.ipa` | 서명 없는 iOS 앱 (AltStore·Sideloadly 등으로 재서명해야 설치 가능) |

- 버전 코드는 GitHub 실행 번호로 **빌드할 때마다 자동으로 올라가서**, 새 APK를 그대로 덮어 설치할 수 있습니다.
- 로그의 **Verify APK signature** 단계에서 서명 인증서(DN, SHA-256)를 확인할 수 있습니다.

> **처음 한 번은 기존 앱을 삭제하세요.**
> 이전 빌드는 실행할 때마다 바뀌는 디버그 키로 서명되어 있어서, 새 키로 서명한 APK는 그 위에 설치되지 않습니다.
> 삭제하면 저장된 차량·주차 기록도 지워집니다. 이후부터는 계속 덮어 설치됩니다.

### 빌드 과정 (`.github/workflows/build.yml`)

1. `flutter create .` — 저장소에 없는 기본 파일(Gradle, Xcode 프로젝트 등)만 생성, 있는 파일은 덮어쓰지 않음
2. `flutter_launcher_icons` — `assets/icon`으로 앱 아이콘 생성
3. `setup_android_signing.sh` — Secrets로 키스토어 복원 + `build.gradle.kts`에 release 서명 추가
4. APK · AAB · iOS(서명 없이) 빌드 → Artifacts 업로드

## 5. 홈 화면 위젯

### Android (2×1)
- 1줄(작게): 차량 번호 · 저장 날짜/시간 — 자리가 부족하면 **차량 번호가 잘리고 날짜·시간은 항상 전부 표시**
- 2줄(크게): 층 · 구역
- **차량별 위젯:** 위젯을 추가하면 표시할 차량을 고르는 창이 뜹니다. 차가 2대면 위젯 2개를 놓고 각각 고르세요.
  - 차량이 1대뿐이면 고르는 창 없이 그 차량으로 정해집니다.
  - Android 12+: 위젯을 길게 눌러 **위젯 설정(연필)** 에서 차량 변경
  - 고른 차량을 삭제하면 가장 최근에 주차를 저장한 차량을 보여 줍니다.
- 터치하면 그 차량의 주차 정보 입력 화면이 열립니다.

### iOS (Xcode에서 한 번 설정 — Mac 필요)
GitHub 빌드만으로는 iOS 위젯이 포함되지 않습니다. 위젯을 넣으려면 Mac의 Xcode에서:

1. `flutter create`로 만든 프로젝트의 `ios/Runner.xcworkspace`를 엽니다.
2. **Runner** 타깃 → Signing & Capabilities → `+ Capability` → **App Groups** → `group.com.hagio.parkingSaver`
3. File → New → Target → **Widget Extension**, 이름 `ParkingWidget` (Live Activity / Configuration Intent 체크 해제)
4. 생성된 Swift 파일을 지우고 `ios/ParkingWidget/ParkingWidget.swift`로 교체 (`ParkingWidgetBundle.swift`도 삭제)
5. **ParkingWidget** 타깃에도 같은 App Group 추가, Minimum Deployments **iOS 17.0** 이상
6. `ios/Runner/Info.plist`에 `ios/Runner_Info_plist_추가항목.xml`의 항목 추가
7. Runner → Build Phases에서 **Embed Foundation Extensions**를 **Run Script(Thin Binary)** 위로 이동
8. 완성된 `ios/` 폴더를 저장소에 커밋하면 이후 GitHub 빌드에도 반영됩니다.

> iOS 홈 화면에는 2×1 크기가 없어 **small(2×2)** 과 잠금 화면 **가로형**을 지원합니다.
> 위젯을 길게 눌러 **위젯 편집 → 차량**에서 차량을 고릅니다.

## 6. 층 추천 원리

예상 층은 GPS·기압 값이 바뀔 때마다 **실시간으로 다시 계산**하며, 아래 순서로 가능한 방법을 씁니다.

1. **이 주차장의 최근 기록 (3시간 이내)** — 현재 위치 80m 안에 저장한 기록과 기압 차 → 높이 차 → 층 수 (한 층 ≈ 3m)
2. **진입 기준 (처음 가는 곳)** — 주차장에 들어가기 전 **지상(1층)의 기압**과 지금 기압을 비교
   - 바깥에서 GPS가 정확하게(±15m) 잡히는 동안 지상 기압을 계속 기억합니다.
     주행 중(약 14km/h 이상)에는 계속 갱신하므로 **주차장 입구 직전 값**이 남습니다.
   - 주차장 안 경사로는 천천히 달리므로 기준이 바뀌지 않습니다.
   - 기준은 **30분** 동안만 씁니다 (날씨에 따른 기압 변화 때문).
   - **앱이 켜진 상태로 진입해야** 기준이 기록됩니다. (백그라운드에서는 센서를 멈춤)
   - 입구가 경사로 중간이거나 층 높이가 3m와 많이 다르면 한 층 정도 틀릴 수 있습니다.
3. **GPS 고도 차** — 1·2가 안 될 때, 이 주차장의 오래된 기록과 비교 (오차 큼)
4. **이 주차장에서 가장 자주 세운 층**

- 추천용 기록은 저장할 때마다 `좌표 + 고도 + 기압 + 층`을 보관합니다 (최대 300개, 차량을 지워도 유지).
- 층 높이·반경·시간 제한은 `lib/services/floor_recommender.dart`, 진입 기준 조건은 `lib/services/live_sensors.dart` 상단 상수로 조절합니다.

## 6-1. 저장 방식

모두 휴대폰 안(`shared_preferences`)에만 저장되며, 앱을 삭제하면 함께 지워집니다.

| 데이터 | 방식 | 지우는 방법 |
|---|---|---|
| 차량별 현재 주차 정보 | 차량당 1건 (덮어쓰기) | 차량 카드 '주차 정보 지우기' |
| 차량별 주차 기록 | 누적 (차량당 최대 200건) | 기록 화면에서 밀어서 삭제 / 전체 삭제, 차량 삭제 시 함께 삭제 |
| 층 추천용 기록 | 누적 (최대 300건, 구역·차량 정보 없음) | 앱 삭제 |

## 7. 색상

| 상태 | 색 |
|---|---|
| 선택한 층 | 블루 `#2F6BFF` + 흰 글씨 |
| 추천 층 | 회색 `#E5E7EB` + 진회색 글씨, 진한 테두리, "추천" 라벨 |
| 기본 | 흰 배경 + 옅은 테두리 |

`lib/theme.dart`의 `AppColors`에서 바꿀 수 있습니다.

## 8. 파일 구조

```
.github/
 ├─ workflows/build.yml              GitHub Actions 빌드 (Android 서명 + iOS)
 └─ scripts/setup_android_signing.sh Secrets → 키스토어 복원 + 서명 설정
assets/icon/                         앱 아이콘 (PNG + 원본 SVG)
lib/
 ├─ main.dart                        앱 시작, 위젯 터치 처리
 ├─ theme.dart                       색상 · 테마 · 입력창 스타일
 ├─ models/car.dart                  Car, ParkingInfo, HistoryEntry, FloorSample
 ├─ services/
 │   ├─ car_store.dart               상태 관리 (차량 · 주차 저장 · 주차 기록)
 │   ├─ storage_service.dart         shared_preferences 저장
 │   ├─ location_service.dart        GPS 권한 · 1회 측정 · 실시간 스트림
 │   ├─ live_sensors.dart            실시간 GPS·기압 공유 + 진입 기준(지상 기압) 기록
 │   ├─ floor_recommender.dart       층 추천 계산
 │   └─ widget_service.dart          홈 위젯에 차량 목록 전달
 ├─ screens/
 │   ├─ home_screen.dart             제목 · 현재 위치 · 차량 추가 · 차량 목록
 │   ├─ history_screen.dart          차량별 주차 기록 (날짜별, 밀어서 삭제)
 │   └─ parking_input_screen.dart    주차 위치 저장 (이전 위치·현재 위치·예상 층·층·구역)
 ├─ widgets/
 │   ├─ current_location_card.dart   현재 위치 카드 (실시간)
 │   ├─ car_card.dart                차량 카드 (수정/삭제/주차 정보 지우기)
 │   └─ car_dialog.dart              차량 추가/수정 시트
 └─ utils/ floor_utils.dart, format.dart
android/app/
 ├─ proguard-rules.pro               release 빌드 시 WorkManager 제거 방지 (시작 시 중단 문제 해결)
 └─ src/main/
     ├─ AndroidManifest.xml          권한 · 위젯 · 차량 선택 창 등록
     ├─ kotlin/com/hagio/parking_saver/
     │   ├─ ParkingWidgetProvider.kt       2×1 위젯
     │   ├─ ParkingWidgetConfigActivity.kt 위젯 추가 시 차량 선택
     │   └─ WidgetCar.kt                   위젯용 차량 데이터 · 위젯↔차량 연결
     └─ res/ layout, xml, drawable, values(-night)   위젯 화면
ios/
 ├─ ParkingWidget/ParkingWidget.swift  iOS 위젯 (차량 선택 지원)
 └─ Runner_Info_plist_추가항목.xml      Info.plist에 넣을 권한·URL 설정
```
