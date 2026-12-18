{ self, pkgs, hostNames, username }:

let
  inherit (pkgs) lib;
  shells = self.devShells.${pkgs.stdenv.hostPlatform.system};
  profiles = lib.concatMap (host: [
    self.homeConfigurations."${username}@${host}".config
    self.nixosConfigurations.${host}.config.home-manager.users.${username}
  ]) hostNames;
  devicePackages = config:
    builtins.filter (p: lib.hasPrefix "android" p.name) config.home.packages;
  tools = devicePackages (builtins.head profiles);
  sameTools = config:
    let vars = config.home.sessionVariables;
    in !(vars ? ANDROID_HOME || vars ? ANDROID_SDK_ROOT || vars ? ANDROID_NDK_HOME)
      && map toString (devicePackages config) == map toString tools;
in
assert builtins.all sameTools profiles;
assert !(shells.android ? ANDROID_NDK_HOME);
assert lib.hasPrefix "${shells.android-ndk.ANDROID_HOME}/ndk/" shells.android-ndk.ANDROID_NDK_HOME;
# 프로젝트 NDK를 내려받거나 에뮬레이터를 부팅하지 않고 공통 도구만 실행합니다.
pkgs.runCommand "android-device-tools-check" {
  nativeBuildInputs = tools;
} ''
  export HOME="$TMPDIR/home" ANDROID_HOME=/other/sdk JAVA_HOME=/other/java
  export ANDROID_SDK_ROOT=/old/sdk ANDROID_USER_HOME="$HOME/.android"
  export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd" JAVA_TOOL_OPTIONS="-Duser.home=$HOME"
  mkdir -p "$ANDROID_AVD_HOME"
  adb version
  fastboot --version
  command -v android-avd
  avdmanager create avd -n test --device pixel_6 \
    --package 'system-images;android-36;google_apis;x86_64' <<< no
  emulator -list-avds | grep -Fx test
  touch "$out"
''
