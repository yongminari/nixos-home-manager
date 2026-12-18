# Android 개발 환경

**PC에서 연결하고 실행할 기기는 Home Manager에서, 앱을 빌드할 버전은 앱 저장소에서 정합니다.** 예를 들어 앱의 `compileSdk`를 올려도 공통 테스트 기기는 그대로 사용할 수 있습니다.

| 관리 위치 | 항목 |
|---|---|
| [공통 Home Manager 모듈](../modules/dev/android.nix) | `adb`, `fastboot`, `emulator`, `avdmanager`, `android-avd`와 Google APIs x86_64 API 36 이미지 |
| [프로젝트 개발 환경](../templates/android/android-shell.nix) | JDK 21, SDK Platform 36, Build Tools 35.0.0·36.0.0. 네이티브 앱에는 NDK r29 (`29.0.14206865`), CMake, Ninja, Make, Python도 포함 |
| 앱 저장소 | `flake.nix`, `android-shell.nix`, `flake.lock`, `.envrc`, 앱의 Gradle Wrapper 또는 자체 빌드 스크립트 |
| 사용자 홈 | 에뮬레이터 데이터와 ADB 키, Gradle 캐시. 서명 키와 기기별 경로도 앱 저장소에 커밋하지 않습니다. |

## 기존 앱에서 바로 빌드하기

앱 루트에서 필요한 명령 하나를 실행합니다. 앱 저장소에 파일을 추가하지 않으며, 이 PC 설정 저장소의 `flake.lock`을 사용합니다.

```bash
# Gradle Wrapper가 있는 Java·Kotlin 앱
nix develop ~/nixos-home-manager#android -c ./gradlew :app:assembleDebug

# C/C++ 또는 JNI를 포함하는 앱
nix develop ~/nixos-home-manager#android-ndk
```

두 번째 명령은 셸을 엽니다. 앱의 빌드 명령을 실행한 뒤 `exit`로 나옵니다. 한 번만 실행할 때는 `-c` 뒤에 앱의 빌드 명령을 붙입니다.

## 앱마다 버전 고정하기

아래 절차는 Flake와 `.envrc`가 없는 Git 저장소에서 사용합니다. 기존 환경이 있으면 [템플릿](../templates/android)의 필요한 설정만 병합합니다.

```bash
# 앱 저장소 루트에서 실행
nix flake init -t ~/nixos-home-manager#android
git add flake.nix android-shell.nix .envrc
nix flake lock --reference-lock-file ~/nixos-home-manager/flake.lock
git add flake.lock
```

1. 네이티브 앱은 기본값인 `withNdk = true;`를 사용합니다. Java·Kotlin만 빌드하면 복사된 `flake.nix`에서 `false`로 바꿉니다.
2. 앱의 `android-shell.nix`에서 `api`, `buildTools`, `ndk`, `jdk`를 프로젝트 요구 사항에 맞춥니다. Gradle을 쓴다면 [Android가 권장하는 ndkVersion](https://developer.android.com/studio/projects/configure-agp-ndk)과 맞춥니다. CMake와 Ninja의 버전은 앱의 Nixpkgs 리비전으로 고정됩니다.
3. `.direnv/`를 앱의 `.gitignore`에 추가합니다. 복사된 파일과 SDK 라이선스 설정을 검토한 뒤 `direnv allow`를 실행합니다. 수정한 설정과 잠금 파일을 앱에 함께 커밋합니다.

`--reference-lock-file`은 PC의 잠금 파일에서 Nixpkgs 리비전을 읽어 앱의 `flake.lock`을 만듭니다. 앱에 필요 없는 입력을 제외한다는 메시지가 나와도 PC의 파일은 그대로 유지됩니다. 이후에는 앱에서 버전을 변경하며 `ns`나 `hms`는 필요 없습니다.

[nix-direnv](https://github.com/nix-community/nix-direnv)가 폴더에 들어가면 환경을 불러오고 나갈 때 이전 값으로 복원합니다. 자동 전환을 쓰지 않으면 `nix develop`을 실행합니다.

## 기존 전역 설정에서 이전하기

- 두 호스트에서 각각 `ns`를 적용하고 다시 로그인합니다. NixOS가 `/etc/profiles/per-user`를 관리하므로 `hms`만 적용하면 이전 Java와 SDK가 경로에 남을 수 있습니다.
- 전역으로 사용하던 `java`, `javac`, SDK 빌드 명령은 프로젝트 환경에서 실행합니다. 두 개발 환경이 `JAVA_HOME`, `ANDROID_HOME`을 지정하고 네이티브 환경은 `ANDROID_NDK_HOME`도 지정합니다.
- SDK는 읽기 전용입니다. 누락된 버전은 앱의 Nix 설정에 추가합니다. Gradle이 이전 SDK를 찾으면 `local.properties`의 `sdk.dir`과 개발 환경의 `ANDROID_HOME`이 같은 경로를 가리키는지 확인합니다. 템플릿은 이 파일을 덮어쓰지 않습니다.
- [Nixpkgs의 Android 지침](https://nixos.org/manual/nixpkgs/unstable/#android)에 맞춰 SDK에 포함된 `aapt2` 경로를 `GRADLE_OPTS`에 추가합니다. Gradle 작업에는 앱의 `./gradlew`를 사용합니다.

## 기기 테스트

`android-avd`는 앱의 SDK와 별도로 공통 이미지와 전용 Java를 사용합니다. 기존 `android-api-36` 데이터는 유지합니다. 아래 Gradle 명령은 앱 개발 환경에서 실행합니다.

1. 실물 폰의 USB·무선 ADB 연결을 해제합니다. 한 터미널에서 `android-avd`를 실행해 둡니다. 첫 실행 시 가상 기기를 생성하고 이후에는 데이터를 재사용합니다.
2. 다른 터미널에서 앱 저장소로 이동해 테스트합니다. `adb devices`에 `emulator-5554`만 있고 부팅 상태가 `1`이면 기기 테스트를 실행합니다. `connectedDebugAndroidTest`는 연결된 여러 기기에서 실행될 수 있습니다.

```bash
./gradlew testDebugUnitTest
adb devices
adb -s emulator-5554 shell getprop sys.boot_completed
./gradlew connectedDebugAndroidTest
adb -s emulator-5554 exec-out screencap -p > screen.png
adb -s emulator-5554 emu kill
```

실물 폰에 설치할 때는 USB 디버깅을 허용한 뒤 `adb devices`에서 일련번호를 확인합니다. 아래 예시는 기본 app 모듈 기준입니다.

```bash
./gradlew :app:assembleDebug
adb -s "폰_일련번호" install -r app/build/outputs/apk/debug/app-debug.apk
```
