{ config, lib, pkgs, inputs, ... }:

let
  idleFile = "${config.xdg.configHome}/ghostty/hypridle-shaders.conf";
  # 출력이 계속되어도 배경을 다시 계산하지 않도록 활성 목록에서 배경만 제외합니다.
  idleConfig = pkgs.writeText "ghostty-idle-shaders.conf" ''
    custom-shader-animation = false
    custom-shader =
    ${lib.concatMapStringsSep "\n" (path: "custom-shader = ${path}")
      (builtins.filter (path: !(lib.hasSuffix "/hexglitch_background.glsl" path))
        config.programs.ghostty.settings.custom-shader)}
  '';
  switchShaders = pkgs.writeShellApplication {
    name = "ghostty-idle-shaders";
    runtimeInputs = with pkgs; [ coreutils procps util-linux ];
    text = ''
      file=${lib.escapeShellArg idleFile}
      exec 9>"$XDG_RUNTIME_DIR/ghostty-idle-shaders.lock"
      flock 9
      case "$1" in
        idle) ln -sT ${idleConfig} "$file" ;;
        resume)
          [[ -L "$file" ]] || exit 0
          unlink "$file"
          ;;
        *) exit 2 ;;
      esac

      # GTK의 설정 재로드 핸들러가 준비된 현재 사용자의 Ghostty만 대상으로 합니다.
      pkill --signal USR2 --require-handler -u "$UID" -x 'ghostty|\.ghostty-wrappe' || [[ $? == 1 ]]
    '';
  };
  shaderCommand = "${switchShaders}/bin/ghostty-idle-shaders";
in

{
  services.hypridle.settings.listener = lib.mkBefore [
    {
      timeout = 300;
      on-timeout = "${shaderCommand} idle";
      on-resume = "${shaderCommand} resume";
    }
  ];

  # 유휴 중 서비스가 재시작되어도 절전 설정이 남지 않도록 합니다.
  systemd.user.services.hypridle.Service = {
    ExecStartPre = [ "-${shaderCommand} resume" ];
    ExecStopPost = [ "-${shaderCommand} resume" ];
  };

  programs.ghostty = {
    enable = true;
    # [셸 통합 활성화] - 새 탭 작업 디렉토리 유지 등의 기능을 위해 활성화
    enableZshIntegration = true;
    enableBashIntegration = true;

    # [Ghostty 설정] - Nix 속성 세트 방식으로 정의
    settings = {
      # 원격 terminfo 설치는 공통 셸 래퍼에서 ghostty +ssh로 처리합니다.
      term = "xterm-ghostty";
      command = "${pkgs.zsh}/bin/zsh";
      
      # [Font]
      font-family = [
        "Maple Mono NF"
        "Jalpullineunoneul"
        "D2Coding ligature"
      ];
      font-size = 12;

      # [Window & Visuals]
      window-decoration = "none";
      window-padding-x = 12;
      window-padding-y = 12;
      theme = "Ayu";
      background-opacity = 1.0;

      # [Process & Shutdown Tune]
      confirm-close-surface = false;
      # 마지막 창이 닫히면 Ghostty 본체를 종료합니다. 자식 scope 종료 정책은 아래에서 별도로 관리합니다.
      quit-after-last-window-closed = true;

      # [Cursor]
      cursor-style = "block";
      # 커서와 발광의 페이드는 cursor_glow.glsl에서 함께 처리합니다.
      cursor-style-blink = false;
      cursor-opacity = 0.0;
      cursor-text = "cell-foreground";

      # [Cursor & Effect Shaders]
      # 은은한 Hexglitch 배경과 Splatter 빛 위에 물결·잔상·둥근 페이드 커서를 합성합니다.
      custom-shader = [
        "${config.home.homeDirectory}/.config/ghostty/shaders/hexglitch_background.glsl"
        "${config.home.homeDirectory}/.config/ghostty/shaders/cursor_splatter.glsl"
        # -- A. 화면 전체 및 테두리 이펙트 (원하는 것 하나만 주석 해제하여 사용 추천) --
        # "${config.home.homeDirectory}/.config/ghostty/shaders/aurora.glsl" # 오로라 테두리 네온 효과
        # "${config.home.homeDirectory}/.config/ghostty/shaders/bettercrt.glsl" # 깔끔한 레트로 CRT 필터
        # "${config.home.homeDirectory}/.config/ghostty/shaders/crt.glsl" # 강한 빈티지 CRT 곡률/스캔라인 필터

        # -- B. 커서 이펙트 (물결 및 이동 거리에 비례하는 잔상) --
        "${config.home.homeDirectory}/.config/ghostty/shaders/ripple_cursor.glsl"
        "${config.home.homeDirectory}/.config/ghostty/shaders/cursor_tail.glsl"
        "${config.home.homeDirectory}/.config/ghostty/shaders/cursor_glow.glsl"
        # 최종 합성 화면에 짧고 약한 타이핑 흔들림을 적용합니다.
        "${config.home.homeDirectory}/.config/ghostty/shaders/screen_shake.glsl"
      ];

      # [Shader Animation Performance Tune]
      # 포커스된 창에서는 입력이 없어도 배경과 발광 애니메이션을 계속 재생합니다.
      custom-shader-animation = true;
      config-file = "?${idleFile}";

      # [Shell Integration]
      shell-integration = "detect";
      # Ghostty의 SSH 통합이 공통 ssh 함수를 덮어쓰지 않도록 합니다.
      shell-integration-features = "no-cursor";

      # [Clipboard]
      clipboard-read = "ask";
      clipboard-write = "allow";

      # [Keybinds] - 요청하신 특정 단축키 비활성화
      keybind = [
        # [텍스트 선택 및 조정]
        "ctrl+shift+a=unbind"
        "shift+arrow_left=unbind"
        "shift+arrow_right=unbind"
        "shift+arrow_up=unbind"
        "shift+arrow_down=unbind"

        # [프롬프트 이동] - Zellij로 전달
        "ctrl+shift+arrow_up=unbind"
        "ctrl+shift+arrow_down=unbind"

        # [탭 관리]
        "ctrl+shift+t=unbind"
        "ctrl+shift+w=unbind"
        "ctrl+tab=unbind"
        "ctrl+shift+tab=unbind"
        "ctrl+shift+arrow_left=unbind"
        "ctrl+shift+arrow_right=unbind"
        "ctrl+page_up=unbind"
        "ctrl+page_down=unbind"
        "ctrl+shift+page_up=unbind"
        "ctrl+shift+page_down=unbind"

        # [특정 번호 탭 이동]
        "alt+1=unbind"
        "alt+2=unbind"
        "alt+3=unbind"
        "alt+4=unbind"
        "alt+5=unbind"
        "alt+6=unbind"
        "alt+7=unbind"
        "alt+8=unbind"
        "alt+9=unbind"
        "alt+digit_1=unbind"
        "alt+digit_2=unbind"
        "alt+digit_3=unbind"
        "alt+digit_4=unbind"
        "alt+digit_5=unbind"
        "alt+digit_6=unbind"
        "alt+digit_7=unbind"
        "alt+digit_8=unbind"

        # [화면 분할 및 이동]
        "ctrl+shift+o=unbind"
        "ctrl+shift+e=unbind"
        "ctrl+alt+arrow_up=unbind"
        "ctrl+alt+arrow_down=unbind"
        "ctrl+alt+arrow_left=unbind"
        "ctrl+alt+arrow_right=unbind"

        # [검색]
        "ctrl+shift+f=unbind"
      ];
    };
  };

  # Ghostty의 터미널별 transient scope에만 적용합니다 (systemd의 하이픈 prefix drop-in).
  # 대화형 Zsh는 SIGTERM을 무시하므로 연결 종료를 알리는 SIGHUP도 전달합니다.
  # 종료 로그에서 Zellij/Patina가 남은 사례가 있어 최종 대기는 이 scope에만 10초로 제한합니다.
  xdg.configFile."systemd/user/app-ghostty-surface-.scope.d/50-shutdown.conf".text = ''
    [Scope]
    SendSIGHUP=yes
    TimeoutStopSec=10s
  '';

  # [GNOME 런처 인식 문제 해결]
  home.file.".local/share/applications/com.mitchellh.ghostty.desktop".source = 
    "${pkgs.ghostty}/share/applications/com.mitchellh.ghostty.desktop";

  # [Ghostty Cursor & Effect Shaders 자동 배포]
  home.file.".config/ghostty/shaders/hexglitch_background.glsl".source = ./shaders/hexglitch_background.glsl;
  home.file.".config/ghostty/shaders/cursor_splatter.glsl".source = ./shaders/cursor_splatter.glsl;
  home.file.".config/ghostty/shaders/ambient_aurora.glsl".source = ./shaders/ambient_aurora.glsl;
  home.file.".config/ghostty/shaders/cursor_glow.glsl".source = ./shaders/cursor_glow.glsl;
  home.file.".config/ghostty/shaders/ripple_cursor.glsl".source = ./shaders/ripple_cursor.glsl;
  home.file.".config/ghostty/shaders/cursor_tail.glsl".source = ./shaders/cursor_tail.glsl;
  home.file.".config/ghostty/shaders/screen_shake.glsl".source = ./shaders/screen_shake.glsl;
  home.file.".config/ghostty/shaders/aurora.glsl".source = "${inputs.ghostty-aurora}/aurora.glsl";
  home.file.".config/ghostty/shaders/bettercrt.glsl".source = "${inputs.ghostty-shaders}/bettercrt.glsl";
  home.file.".config/ghostty/shaders/crt.glsl".source = "${inputs.ghostty-shaders}/crt.glsl";
}
