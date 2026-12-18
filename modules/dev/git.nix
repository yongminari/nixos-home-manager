{
  programs.git = {
    enable = true;
    lfs.enable = true;

    settings = {
      user = {
        name = "yongminari";
        email = "easyid21c@gmail.com";
      };
      init.defaultBranch = "main";
    };
  };

  # Delta: Syntax-highlighted git pager
  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      line-numbers = true;
      side-by-side = true;
      syntax-theme = "OneHalfDark";
    };
  };

  # Lazygit Configuration
  programs.lazygit = {
    enable = true;
    settings = {
      git = {
        log = {
          showGraph = "always";
        };
      };
    };
  };

  # GitUI: A fast TUI for git written in Rust
  programs.gitui = {
    enable = true;
    keyConfig = ''
      (
          move_left: Some(( code: Char('h'), modifiers: "")),
          move_right: Some(( code: Char('l'), modifiers: "")),
          move_up: Some(( code: Char('k'), modifiers: "")),
          move_down: Some(( code: Char('j'), modifiers: "")),

          // Shift+S는 커밋 목록의 체크아웃이 먼저 처리합니다.
          stash_open: Some(( code: Char('l'), modifiers: "")),
          // 변경 폐기와 마지막 커밋 취소는 기본값 Shift+D, Shift+U로 구분합니다.
          tab_toggle: Some(( code: Char('l'), modifiers: "CONTROL")),
          tab_toggle_reverse: Some(( code: Char('h'), modifiers: "CONTROL")),

          open_help: Some(( code: Char('?'), modifiers: "")),
      )
    '';
  };
}

