{ config, lib, pkgs, ... }:

{
  imports = [ ../hardware/srs-x99.nix ];

  # --- [1. Desktop Environment (GNOME & Niri)] ---
  services.xserver.enable = true;
  services.displayManager.gdm.enable = true;
  # 이전 GDM greeter UID 배치만 로그인 화면이 시작되기 전에 한 번 정정합니다.
  systemd.services.gdm-greeter-uid-migration = lib.mkIf
    (map (name: config.users.users.${name}.uid or null)
      [ "gdm-greeter" "gdm-greeter-2" "gdm-greeter-3" "gdm-greeter-4" "gdm-greeter-5" ]
      == [ 60578 60579 60580 60581 60582 ]) {
    description = "Migrate legacy GDM greeter UIDs";
    wantedBy = [ "display-manager.service" ];
    before = [ "display-manager.service" ];
    restartIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [ pkgs.gawk pkgs.shadow pkgs.systemd ];
    script = builtins.readFile ./migrate-gdm-greeter-uids.sh;
  };

  services.desktopManager.gnome.enable = true;
  services.xserver.xkb = { layout = "us"; variant = ""; };

  environment.gnome.excludePackages = (with pkgs; [
    firefox gnome-tour gnome-maps gnome-weather
  ]);

  programs.niri.enable = true;
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gnome pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "*";
    # Niri의 X11 앱에서 Nautilus 파일 선택 창이 충돌하므로 GTK를 사용합니다.
    config.niri."org.freedesktop.impl.portal.FileChooser" = "gtk";
  };

  # --- [2. Input Method & Fonts] ---
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      addons = with pkgs; [ fcitx5-hangul fcitx5-gtk fcitx5-lua ];
      waylandFrontend = true;

      # 모든 호스트에 동일한 영문/한글 두벌식 기본값을 제공합니다.
      settings = {
        inputMethod = {
          "Groups/0" = {
            Name = "Default";
            "Default Layout" = "us";
            DefaultIM = "hangul";
          };
          "Groups/0/Items/0".Name = "keyboard-us";
          "Groups/0/Items/1".Name = "hangul";
          GroupOrder."0" = "Default";
        };
        globalOptions = {
          "Hotkey/TriggerKeys" = {
            "0" = "Shift+space";
            "1" = "Zenkaku_Hankaku";
          };
          Behavior.ActiveByDefault = false;
        };
        addons.hangul.globalSection.Keyboard = "Dubeolsik";
      };
    };
  };

  fonts.packages = with pkgs; [ maple-mono.NF d2coding ];
  fonts.fontconfig = {
    enable = true;
    antialias = true;
    hinting = {
      enable = true;
      style = "full"; # 힌팅 강도를 최대로 설정하여 번짐 방지
    };
    subpixel = {
      rgba = "rgb";
      lcdfilter = "default";
    };
    defaultFonts = {
      monospace = [ "Maple Mono NF" "D2Coding" ];
      sansSerif = [ "Maple Mono NF" "D2Coding" ];
      serif = [ "Maple Mono NF" "D2Coding" ];
    };
  };

  # --- [3. Desktop Services] ---
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;

    # GDM 종료 시 Xwayland 연결 해제 후 x11-bell이 충돌하는 문제 우회.
    # NixOS의 로그인 화면 계정에만 적용하며 사용자 세션의 오디오는 유지합니다.
    extraConfig.pipewire."90-gdm-disable-x11-bell" = {
      "context.properties.rules" = [
        {
          matches = [
            { "application.process.user" = "~^gdm-greeter(-[2-5])?$"; }
          ];
          actions.update-props."module.x11.bell" = false;
        }
      ];
    };
  };

  # Codex Voice처럼 ALSA를 내장한 프로그램은 /usr/share에서 설정을 찾고
  # NixOS의 49-pipewire-modules.conf에 있는 libs.native 문법을 읽지 못합니다.
  # 이 경로에서만 자동 로딩을 끄고 표준 lib 문법으로 PipeWire를 연결합니다.
  environment.etc."alsa-compat/alsa.conf".text =
    let
      pipewire = config.services.pipewire.package;
      modules = "${pipewire}/lib/alsa-lib";
      configs = "${pipewire}/share/alsa/alsa.conf.d";
    in
    ''
      <${pkgs.alsa-lib}/share/alsa/alsa.conf>
      !@hooks []
      pcm_type.pipewire.lib "${modules}/libasound_module_pcm_pipewire.so"
      ctl_type.pipewire.lib "${modules}/libasound_module_ctl_pipewire.so"
      <${configs}/50-pipewire.conf>
      <${configs}/99-pipewire-default.conf>
    '';

  systemd.tmpfiles.rules = [
    "L /usr/share/alsa/alsa.conf - - - - /etc/alsa-compat/alsa.conf"
  ];

  services.upower.enable = true;
  hardware.bluetooth.enable = true;
  services.printing.enable = true;
  security.rtkit.enable = true;
}
