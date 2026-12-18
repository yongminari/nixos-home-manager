{ ... }:

let
  isSsh = ''[SSH_CLIENT SSH_TTY SSH_CONNECTION] | any {|key| not ($env | get -o $key | is-empty) }'';
in
{
  programs.nushell = {
    enable = true;
    
    # [Nushell Settings] - 퍼지 검색 및 고도화된 완성 설정
    settings = {
      show_banner = false;
      edit_mode = "vi";
      completions = {
        case_sensitive = false;
        quick = true;
        partial = true;
        algorithm = "fuzzy"; # 퍼지 검색 활성화
        external = { 
          enable = true; 
          max_results = 100; 
        };
      };
    };

    envFile.text = ''
      # 기존 PATH 순서를 유지하고 실제로 존재하는 Nix 경로만 보완합니다.
      let hm_bin = ($env.HOME | path join ".local" "state" "nix" "profiles" "home-manager" "home-path" "bin")

      $env.PATH = (
        $env.PATH
        | split row (char esep)
        | append ([$hm_bin "/run/current-system/sw/bin" "/nix/var/nix/profiles/default/bin"] | where {|dir| $dir | path exists })
        | uniq
      )
      # [Environment Detection]
      let is_ssh = (${isSsh})
      # [SSH Starship 설정 연동]
      if ($is_ssh) {
        $env.STARSHIP_CONFIG = ($env.HOME | path join ".config" "starship-ssh.toml")
      }
    '';

    extraConfig = ''
      # [Welcome Message]
      ^welcome-msg

      # [SSH Wrapper]
      def --wrapped ssh [...args: string] {
        let is_ssh = (${isSsh})
        let in_multiplexer = (not ($env | get -o ZELLIJ | is-empty)) or (not ($env | get -o TMUX | is-empty))
        let is_ghostty = ($env.TERM? == "xterm-ghostty") or ($env.TERM_PROGRAM? == "Ghostty")
        let is_kitty = ($env.TERM? == "xterm-kitty") or ($env.TERM_PROGRAM? == "kitty")
        if (not $is_ssh) and (not $in_multiplexer) and $is_ghostty and ($args | length) > 0 {
          ^ssh-session ghostty +ssh ...$args
        } else if (not $is_ssh) and (not $in_multiplexer) and $is_kitty and ($args | length) > 0 {
          ^ssh-session kitty +kitten ssh ...$args
        } else {
          with-env { TERM: "xterm-256color", COLORTERM: "truecolor" } {
            ^ssh-session ssh ...$args
          }
        }
      }

      # [Zellij SSH]
      # 사용법: zellij-ssh [SSH 옵션] 사용자@호스트
      def --wrapped zellij-ssh [...args: string] {
        if ($args | is-empty) {
          error make { msg: "Usage: zellij-ssh [ssh options] user@host" }
        }
        ssh ...(["-t"] ++ $args ++ ["zsh -ic zellij"])
      }

      # [Zellij Wrapper]
      def --wrapped zellij [...args] {
        let is_ssh = (${isSsh})
        if $is_ssh {
          ^zellij --config ($env.HOME | path join ".config" "zellij" "remote.kdl") ...$args
        } else {
          ^zellij ...$args
        }
      }
    '';
  };
}
