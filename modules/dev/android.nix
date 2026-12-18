{ pkgs, ... }:

let
  # 이 API는 공통 테스트 기기용입니다. 앱의 compileSdk와 빌드 도구는 프로젝트에서 정합니다.
  api = "36";
  device = pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ api ];
    toolsVersion = null; # 구형 SDK Tools 대신 cmdline-tools를 사용합니다.
    buildToolsVersions = [ ];
    includeCmake = false;
    includeNDK = false;
    includeEmulator = true;
    includeSystemImages = true;
    systemImageTypes = [ "google_apis" ];
    abiVersions = [ "x86_64" ];
  };

  # 앱 devShell 안에서도 가상 기기는 공통 이미지와 cmdline-tools의 Java를 사용합니다.
  deviceTools = pkgs.runCommand "android-device-tools" {
    nativeBuildInputs = [ pkgs.makeWrapper ];
  } ''
    mkdir -p "$out/bin"
    for tool in emulator avdmanager; do
      makeWrapper "${device.androidsdk}/bin/$tool" "$out/bin/$tool" \
        --set ANDROID_HOME "${device.androidsdk}/libexec/android-sdk" \
        --unset ANDROID_SDK_ROOT \
        --unset JAVA_HOME \
        --prefix PATH : "${pkgs.which}/bin"
    done
  '';

  # SDK는 읽기 전용으로 공유하고 가상 기기 데이터는 사용자 홈에 보관합니다.
  avd = pkgs.writeShellApplication {
    name = "android-avd";
    runtimeInputs = [ deviceTools device.platform-tools pkgs.gnugrep ];
    text = ''
      name="android-api-${api}"
      if ! emulator -list-avds | grep -Fxq "$name"; then
        avdmanager create avd --name "$name" --device pixel_6 \
          --package "system-images;android-${api};google_apis;x86_64" <<< no
      fi
      exec emulator -avd "$name" -port 5554 -accel on -gpu software \
        -no-window -no-audio -no-boot-anim -no-snapshot
    '';
  };
in
{
  home.packages = [ device.platform-tools deviceTools avd ];
}
