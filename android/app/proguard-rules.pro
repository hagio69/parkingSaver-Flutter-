# release 빌드에서 R8이 WorkManager/Room 클래스를 지우거나 이름을 바꿔
# "Failed to create an instance of androidx.work.impl.WorkDatabase" 로 앱이 시작하자마자
# 중단되는 문제 방지. (WorkManager는 home_widget 패키지가 사용)
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class * extends androidx.work.ListenableWorker { *; }
-dontwarn androidx.work.**
-dontwarn androidx.room.**

# 홈 위젯
-keep class es.antonborri.home_widget.** { *; }
-keep class com.hagio.parking_saver.** { *; }
