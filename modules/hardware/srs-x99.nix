{ config, pkgs, ... }:

let
  kernel = config.boot.kernelPackages.kernel;
in
{
  # SRS-X99의 S32_LE 모드 3개 중 첫 번째(16bit)가 선택되는 문제를
  # 해결합니다. 전체 커널 대신 동일 버전의 USB 오디오 모듈만 빌드합니다.
  boot.extraModulePackages = [
    (pkgs.stdenv.mkDerivation {
      pname = "snd-usb-audio-srs-x99";
      version = kernel.modDirVersion;
      inherit (kernel) src;
      nativeBuildInputs = kernel.moduleBuildDependencies;

      unpackPhase = ''
        tar -xf "$src" --strip-components=3 --wildcards 'linux-*/sound/usb/*'
      '';
      patches = [ ./srs-x99.patch ];
      postPatch = ''
        sed -i '/^# Toplevel Module Dependency/,$d' Makefile
        echo 'obj-m += snd-usb-audio.o' >> Makefile
      '';
      makeFlags = config.boot.kernelPackages.kernelModuleMakeFlags ++ [
        "-C" "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
        "M=$(PWD)"
        "INSTALL_MOD_PATH=$(out)"
        "INSTALL_MOD_DIR=updates"
        "DEPMOD=true"
      ];
      enableParallelBuilding = true;
      buildFlags = [ "modules" ];
      installTargets = [ "modules_install" ];
    })
  ];
}
