{ pkgs, withNdk ? false }:

let
  # 앱의 compileSdk, buildToolsVersion, ndkVersion과 맞춥니다.
  jdk = pkgs.jdk21;
  api = "36";
  buildTools = "36.0.0";
  ndk = "29.0.14206865";
  android = pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ api ];
    toolsVersion = null;
    buildToolsVersions = [ "35.0.0" buildTools ];
    includeNDK = withNdk;
    ndkVersions = [ ndk ];
    # CMake와 Ninja는 프로젝트의 nixpkgs 리비전으로 고정합니다.
    includeCmake = false;
    includeEmulator = false;
    includeSystemImages = false;
  };
  # SDK 도구가 같은 NDK를 두 번 읽지 않도록 중복된 구형 별칭만 제외합니다.
  sdkPackage = android.androidsdk.overrideAttrs (old: pkgs.lib.optionalAttrs withNdk {
    postFixup = (old.postFixup or "") + ''
      root="$out/libexec/android-sdk"
      if [[ -L "$root/ndk-bundle" && "$root/ndk-bundle" -ef "$root/ndk/${ndk}" ]]; then
        unlink "$root/ndk-bundle"
      fi
    '';
  });
  sdk = "${sdkPackage}/libexec/android-sdk";

  # SDK 전체를 PATH 앞에 넣으면 앱의 avdmanager가 공통 가상 기기를 찾지 못합니다.
  projectTools = pkgs.runCommand "android-project-tools" { } ''
    mkdir -p "$out/bin"
    for tool in ${sdk}/cmdline-tools/*/bin/*; do
      if [[ $tool != */avdmanager ]]; then
        ln -s "$tool" "$out/bin/"
      fi
    done
  '';
in
pkgs.mkShellNoCC ({
  packages = [ jdk projectTools ] ++ pkgs.lib.optionals withNdk [
    pkgs.cmake
    pkgs.ninja
    pkgs.gnumake
    pkgs.python3
  ];

  JAVA_HOME = jdk.home;
  ANDROID_HOME = sdk;
  shellHook = ''
    unset ANDROID_SDK_ROOT ANDROID_NDK_ROOT
    # 공통 adb·fastboot가 없는 PC에서도 기기에 연결할 수 있게 합니다.
    export PATH="$ANDROID_HOME/build-tools/${buildTools}:$PATH:${android.platform-tools}/bin"
    # NixOS에서 실행 가능한 SDK의 aapt2를 Gradle에도 지정합니다.
    export GRADLE_OPTS="''${GRADLE_OPTS:+$GRADLE_OPTS }-Dorg.gradle.project.android.aapt2FromMavenOverride=$ANDROID_HOME/build-tools/${buildTools}/aapt2"
  '' + (if withNdk then ''
    export PATH="$ANDROID_NDK_HOME:$PATH"
  '' else ''
    unset ANDROID_NDK_HOME
  '');
} // pkgs.lib.optionalAttrs withNdk {
  ANDROID_NDK_HOME = "${sdk}/ndk/${ndk}";
})
