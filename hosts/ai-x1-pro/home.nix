{ pkgs, ... }:

let
  # NVIDIA eGPU 장애 진단 중에는 Spotify의 Chromium GPU 가속을 끕니다.
  spotify = pkgs.writeShellScript "spotify" ''
    exec ${pkgs.spotify}/bin/spotify --disable-gpu "$@"
  '';
in
{
  home.file.".local/bin/spotify".source = spotify;
  xdg.dataFile."applications/spotify.desktop".source = pkgs.runCommand "spotify.desktop" { } ''
    substitute ${pkgs.spotify}/share/applications/spotify.desktop "$out" \
      --replace-fail "TryExec=spotify" "TryExec=${spotify}" \
      --replace-fail "Exec=spotify %U" "Exec=${spotify} %U"
  '';

  # 드라이버와 같은 버전의 nvidia-smi로 조회만 하고 장애 직전 상태를 저널에 남깁니다.
  systemd.user.services.nvidia-gpu-log = {
    Unit = {
      Description = "Log NVIDIA eGPU telemetry every 15 seconds";
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.coreutils}/bin/stdbuf -oL /run/current-system/sw/bin/nvidia-smi -i 00000000:C5:00.0 --query-gpu=temperature.gpu,power.draw,clocks.gr,clocks.mem,utilization.gpu,memory.used,pstate,pcie.link.gen.current,pcie.link.width.current --format=csv --loop=15";
      Restart = "always";
      RestartSec = "30s";
      StandardOutput = "journal";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # 컨트롤센터·런처 등 바 이외 Noctalia UI의 호스트별 배율입니다.
  programs.noctalia.settings.accessibility.ui_scale = 1.5;

  # Qt6/NVIDIA의 Wayland EGL 컨텍스트 오류(3009)를 XWayland + GLX로 우회합니다.
  programs.sioyek.package = pkgs.symlinkJoin {
    name = "sioyek-xwayland-${pkgs.sioyek.version}";
    paths = [ pkgs.sioyek ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/sioyek"
      makeWrapper ${pkgs.sioyek}/bin/sioyek "$out/bin/sioyek" \
        --set QT_QPA_PLATFORM xcb \
        --set QT_XCB_GL_INTEGRATION xcb_glx

      rm "$out/share/applications/sioyek.desktop"
      cp ${pkgs.sioyek}/share/applications/sioyek.desktop "$out/share/applications/sioyek.desktop"
      chmod u+w "$out/share/applications/sioyek.desktop"
      substituteInPlace "$out/share/applications/sioyek.desktop" \
        --replace-fail "Exec=sioyek %f" "Exec=$out/bin/sioyek %f" \
        --replace-fail "TryExec=sioyek" "TryExec=$out/bin/sioyek"
    '';
    meta = pkgs.sioyek.meta;
  };

  # AMD/NVIDIA 혼합 구성: GLX/GBM/VA-API 공급자는 자동 선택합니다.
  # NVIDIA를 명시할 앱은 nvidia-offload로 실행합니다(GLX/Vulkan).
  # LIBVA_DRIVER_NAME 전역 지정은 AMD 영상 가속 선택까지 덮어씁니다.
  local.desktop = {
    # DP 절전 복귀 우회: 꺼지기 15초 전 60Hz, 입력 시 기존 주사율 복원.
    monitorOffTimeout = 900;
    monitorIdleRefresh = {
      enable = true;
      blur = true;
      output = "Hexium Ltd. 40LGD5KGM 0000000000000";
    };
    scale = "1.0";
    isLaptop = false;
    # Noctalia의 Wayland 모델명과 1.25배 배율 기준 논리 해상도입니다.
    lockDisplays = {
      left = { output = "40LGD5KGM"; width = 4096; height = 1728; };
      right = { output = "SAMSUNG"; width = 3072; height = 1728; };
    };
    outputs = {
      left = "Hexium Ltd. 40LGD5KGM 0000000000000";
      right = "Samsung Electric Company SAMSUNG Unknown";
    };
    extraConfig = ''
      output "Hexium Ltd. 40LGD5KGM 0000000000000" {
          mode "5120x2160@120"
          scale 1.25
          position x=0 y=0
      }
      output "Samsung Electric Company SAMSUNG Unknown" {
          off
          mode "3840x2160@60"
          scale 1.25
          position x=4096 y=0
      }
    '';
  };
}
