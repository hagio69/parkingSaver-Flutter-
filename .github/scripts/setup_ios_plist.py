#!/usr/bin/env python3
"""iOS Info.plist 에 앱에 필요한 항목을 추가한다 (flutter create 이후 실행).

- NSMotionUsageDescription            : 기압계(CMAltimeter). 없으면 앱이 시작하자마자 종료됨
- NSLocationWhenInUseUsageDescription : GPS. 없으면 위치 권한을 요청할 수 없음
- CFBundleURLTypes                    : 위젯 터치 시 앱을 여는 parkingsaver:// 주소
- FlutterDeepLinkingEnabled = false   : 위젯 주소는 home_widget 이 처리
"""
import plistlib
import sys

path = sys.argv[1] if len(sys.argv) > 1 else "ios/Runner/Info.plist"

with open(path, "rb") as f:
    plist = plistlib.load(f)

plist["NSMotionUsageDescription"] = "주차 층을 추천하기 위해 기압 센서를 사용합니다."
plist["NSLocationWhenInUseUsageDescription"] = (
    "주차 위치의 GPS 좌표와 고도를 저장하기 위해 위치 정보를 사용합니다."
)
plist["CFBundleURLTypes"] = [
    {
        "CFBundleURLName": "com.hagio.parkingSaver",
        "CFBundleURLSchemes": ["parkingsaver"],
    }
]
plist["FlutterDeepLinkingEnabled"] = False

with open(path, "wb") as f:
    plistlib.dump(plist, f)

print(f"Info.plist 설정 완료: {path}")
