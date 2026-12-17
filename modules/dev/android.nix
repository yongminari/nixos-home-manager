{ pkgs, ... }:

let
  api = "36";
  sdk = (pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ api ];
    buildToolsVersions = [ "35.0.0" "36.0.0" ];
    includeCmake = false;
    includeEmulator = true;
    includeSystemImages = true;
    systemImageTypes = [ "google_apis" ];
    abiVersions = [ "x86_64" ];
  }).androidsdk;
  # SDK는 읽기 전용으로 공유하고 가상 기기 데이터는 사용자 홈에 보관합니다.
  avd = pkgs.writeShellApplication {
    name = "android-avd";
    runtimeInputs = [ sdk pkgs.jdk21 ];
    text = ''
      export ANDROID_HOME="${sdk}/libexec/android-sdk"
      export JAVA_HOME="${pkgs.jdk21.home}"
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
  home.packages = [ pkgs.jdk21 sdk avd ];
  home.sessionVariables = {
    ANDROID_HOME = "${sdk}/libexec/android-sdk";
    JAVA_HOME = pkgs.jdk21.home;
  };
}
