{ lib, pkgs, ... }:

let
  # cmake-format 0.6.13의 wheel은 cmakelang이라는 이름으로 배포됩니다.
  server = pkgs.cmake-language-server;
  needsCmakeFormatFix = lib.any (pkg: (pkg.pname or "") == "cmake-format")
    (server.nativeBuildInputs or []);
  cmakeServer = if needsCmakeFormatFix then
    server.override {
      cmake-format = pkgs.cmake-format.overridePythonAttrs { pname = "cmakelang"; };
    }
  else
    server;
in
{
  warnings = lib.optional (!needsCmakeFormatFix)
    "cmake-language-server가 기존 cmake-format 테스트 의존성을 사용하지 않아 임시 패치를 건너뜁니다. modules/dev/dev-tools.nix에서 패치와 경고를 제거하고 pkgs.cmake-language-server를 사용하세요.";

  home.packages = with pkgs; [
    # [검색 및 파일 제어 도구]
    gh              # GitHub CLI
    glab            # GitLab CLI
    vcs2l           # VCS tool for multiple repositories (replacement for vcstool)
    bubblewrap      # Codex CLI Linux sandbox runtime
    
    # [개발 보조 도구 (LSP/Parsers)]
    tree-sitter   # Tree-sitter CLI (Fix checkhealth error)
    nil           # Nix Language Server
    ast-grep      # ast-grep CLI
    gopls         # Go LSP
    clang-tools   # clangd 등 (헤더 검색 등 에디터용)
    pyright       # Python LSP
    bash-language-server # Bash/Shell LSP
    yaml-language-server # YAML LSP
    taplo         # TOML LSP
    vscode-langservers-extracted # JSON, HTML, CSS LSP
    cmakeServer   # CMake LSP
    autotools-language-server # Makefile, autotools LSP

    # [현대적 대체 도구]
    sd              # sed 대체 (find & replace)
    xh              # curl/httpie 대체

    # [Keyboard Development]
    qmk             # QMK Firmware CLI
  ];

  # Codex와 Antigravity는 각 업스트림의 최신 버전을 ~/.local/bin에 설치합니다.
  home.sessionPath = [ "$HOME/.local/bin" ];

  home.file = {
    ".local/bin/update-codex" = {
      source = ../../scripts/update-codex.sh;
      executable = true;
    };
    ".local/bin/update-agy" = {
      source = ../../scripts/update-agy.sh;
      executable = true;
    };
    ".local/bin/update-ai-tools" = {
      source = ../../scripts/update-ai-tools.sh;
      executable = true;
    };
  };
}
