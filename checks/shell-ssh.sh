#!/usr/bin/env bash
set -euo pipefail

# Nix에서 전달한 파일을 확인한 뒤 임시 디렉터리에서만 테스트합니다.
: "${shellCommon:?}" "${nuEnv:?}" "${nuConfig:?}"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"

# 모의 명령으로 인자만 확인하고 SSH 연결이나 Zellij 세션은 만들지 않습니다.
export HOME="$work/home" SSH_CONNECTION=mock TERM=xterm-ghostty
export TERMINFO_DIRS="$work/profile/share/terminfo"
unset TERMINFO SSH_CLIENT SSH_TTY ZELLIJ TMUX STARSHIP_CONFIG
mkdir -p "$HOME/bin" "$TERMINFO_DIRS"
printf '%s|test terminal, cols#80, lines#24,\n' xterm-ghostty xterm-kitty > terminal.src
tic -o "$TERMINFO_DIRS" terminal.src
printf '#!%s\necho "$@"\n' "$BASH" > "$HOME/bin/zellij"
printf '#!%s\nexit 0\n' "$BASH" > "$HOME/bin/welcome-msg"
chmod +x "$HOME/bin/zellij" "$HOME/bin/welcome-msg"
ln -s zellij "$HOME/bin/ssh-session"
export PATH="$HOME/bin:$PATH"

for shell in bash zsh; do
  "$shell" -es <<'SHELL'
    original_dirs=$TERMINFO_DIRS
    for terminal in xterm-ghostty xterm-kitty; do
      export TERM=$terminal
      source "$shellCommon"
      test "$TERMINFO_DIRS" = "$HOME/.terminfo:$original_dirs"
      test "$TERM" = "$terminal"
      test "$COLORTERM" = truecolor
    done
    # 항목이 없을 때만 xterm-256color로 대체합니다.
    infocmp() { return 1; }
    source "$shellCommon"
    test "$TERM" = xterm-256color
    test "$STARSHIP_CONFIG" = "$HOME/.config/starship-ssh.toml"
    test "$(zellij -s demo)" = "--config $HOME/.config/zellij/remote.kdl -s demo"
    test "$(ssh -p 2222 example)" = "ssh -p 2222 example"
SHELL
done

# Nushell에서 평가할 표현식을 그대로 전달합니다.
# shellcheck disable=SC2016
nu --env-config "$nuEnv" --config "$nuConfig" -c '
  use std/assert
  assert equal $env.STARSHIP_CONFIG ($env.HOME | path join .config starship-ssh.toml)
  assert equal (zj -s demo | str trim) $"--config ($env.HOME)/.config/zellij/remote.kdl -s demo"
  assert equal (ssh -p 2222 example | str trim) "ssh -p 2222 example"
  let matches = (do $env.config.completions.external.completer {command: ["g" "sta"]})
  assert ("status" in $matches.display)
'
