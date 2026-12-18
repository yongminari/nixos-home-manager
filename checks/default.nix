{ self, pkgs, hostNames, username }:

let
  lib = pkgs.lib;
  common = self.homeConfigurations."${username}@${builtins.head hostNames}".config;
  niriCheck = hostName:
    let
      home = self.homeConfigurations."${username}@${hostName}";
      integrated = self.nixosConfigurations.${hostName}.config.home-manager.users.${username};
      configText = home.config.xdg.configFile."niri/config.kdl".text;
      configFile = pkgs.writeText "niri-${hostName}.kdl" configText;
    in
    # Force standalone Home Manager evaluation as well as NixOS evaluation.
    builtins.seq home.activationPackage.drvPath (
      assert configText == integrated.xdg.configFile."niri/config.kdl".text;
      assert home.config.xdg.configFile."niri/binds.kdl".text == integrated.xdg.configFile."niri/binds.kdl".text;
      assert (lib.hasInfix "toggle-touchpad.sh" (configText + home.config.xdg.configFile."niri/binds.kdl".text))
        == home.config.local.desktop.isLaptop;
      pkgs.runCommand "niri-config-${hostName}" {
        nativeBuildInputs = [ pkgs.niri ];
      } ''
        mkdir -p config
        cp ${configFile} config/config.kdl
        cp ${home.config.xdg.configFile."niri/binds.kdl".source} config/binds.kdl
        ${lib.optionalString home.config.local.desktop.isLaptop ''
          bash ${../scripts/initialize-niri-touchpad.sh} \
            config/touchpad-control.kdl ${../modules/desktop/niri/touchpad-default.kdl}
        ''}
        ${lib.optionalString home.config.local.desktop.monitorIdleRefresh.blur ''
          cp ${../modules/desktop/niri/blur-default.kdl} config/idle-blur.kdl
          chmod u+w config/idle-blur.kdl
        ''}
        niri validate --config config/config.kdl
        ${lib.optionalString home.config.local.desktop.monitorIdleRefresh.blur ''
          printf 'blur {\n passes 1\n offset 0.25\n}\n' > config/idle-blur.kdl
          niri validate --config config/config.kdl
        ''}
        touch "$out"
      ''
    );
in
builtins.listToAttrs (map (hostName: {
  name = "niri-${hostName}";
  value = niriCheck hostName;
}) hostNames) // {
  android = import ./android.nix { inherit self pkgs hostNames username; };

  hypridle-brightness = pkgs.runCommand "hypridle-brightness" {
    nativeBuildInputs = [ pkgs.python3 pkgs.bash pkgs.util-linux pkgs.shellcheck ];
  } ''
    shellcheck ${../modules/desktop/hypridle-brightness-state.sh}
    python3 ${./hypridle-brightness.py} ${../modules/desktop/hypridle-brightness-state.sh}
    touch "$out"
  '';

  adaptive-close = pkgs.runCommand "adaptive-close" {
    nativeBuildInputs = [ pkgs.python3 ];
  } ''
    python3 ${./adaptive-close.py} ${../modules/desktop/niri/adaptive-close.py}
    touch "$out"
  '';

  evacuate-output = pkgs.runCommand "evacuate-output" {
    nativeBuildInputs = [ pkgs.python3 ];
  } ''
    python3 ${./evacuate-output.py} ${../modules/desktop/niri/evacuate-output.py}
    touch "$out"
  '';

  noctalia-wallpaper-sync = pkgs.runCommand "noctalia-wallpaper-sync" {
    nativeBuildInputs = [ pkgs.python3 ];
  } ''
    python3 ${./noctalia-wallpaper-sync.py} ${../modules/services/noctalia-wallpaper-sync.py}
    touch "$out"
  '';

  monitor-idle-refresh = pkgs.runCommand "monitor-idle-refresh" {
    nativeBuildInputs = [ pkgs.python3 ];
  } ''
    python3 ${./monitor-idle-refresh.py} ${../modules/desktop/monitor-idle-refresh.py}
    touch "$out"
  '';

  zellij-noctalia = pkgs.runCommand "zellij-noctalia-configs" {} ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    ${lib.concatMapStringsSep "\n" (hostName:
      let
        cfg = self.homeConfigurations."${username}@${hostName}".config;
        files = cfg.xdg.configFile;
      in ''
        echo "Checking ${hostName}"
        ${cfg.programs.noctalia.package}/bin/noctalia config validate ${files."noctalia/config.toml".source}
        for file in ${files."zellij/config.kdl".source} ${files."zellij/remote.kdl".source}; do
          ${cfg.programs.zellij.package}/bin/zellij --config "$file" setup --check
        done
      '') hostNames}
    touch "$out"
  '';

  shell-ssh = pkgs.runCommand "shell-ssh" {
    nativeBuildInputs = with pkgs; [ bash zsh nushell carapace git ncurses ];
    shellCommon = ../modules/core/shell/shell-common.sh;
    nuEnv = pkgs.writeText "env.nu" common.programs.nushell.envFile.text;
    nuConfig = common.home.file."${common.xdg.configHome}/nushell/config.nu".source;
  } ''
    bash ${./shell-ssh.sh}
    touch "$out"
  '';

  neovim = pkgs.runCommand "neovim-config" {
    nativeBuildInputs = [ common.programs.neovim.finalPackage pkgs.nil pkgs.git ];
  } ''
    export HOME="$TMPDIR/home" TERM=xterm-256color
    mkdir -p "$HOME/.config/nvim" "$HOME/.local/share/nvim/site/pack"
    ln -s ${common.xdg.configFile."nvim/init.lua".source} "$HOME/.config/nvim/init.lua"
    ln -s ${../modules/dev/neovim/lua} "$HOME/.config/nvim/lua"
    ln -s ${common.home.file."${common.xdg.dataHome}/nvim/site/pack/hm".source} "$HOME/.local/share/nvim/site/pack/hm"
    nvim --headless -i NONE -c 'luafile ${./neovim.lua}' -c 'qa!'
    touch "$out"
  '';

  starship-profile-switch = pkgs.runCommand "starship-profile-switch" {
    nativeBuildInputs = [ pkgs.bash pkgs.zsh pkgs.nushell ];
    starshipPackage = common.programs.starship.package;
    originalStarship = pkgs.starship;
  } ''
    bash ${./starship-profile-switch.sh}
    touch "$out"
  '';

  shell-scripts = pkgs.runCommand "shell-scripts" {
    nativeBuildInputs = [ pkgs.shellcheck ];
  } ''
    shellcheck ${../scripts}/*.sh
    touch "$out"
  '';

  touchpad-state = pkgs.runCommand "touchpad-state" {} ''
    target="$TMPDIR/fresh home/niri/touchpad-control.kdl"
    defaults=${../modules/desktop/niri/touchpad-default.kdl}
    bash ${../scripts/initialize-niri-touchpad.sh} "$target" "$defaults"
    cmp "$target" "$defaults"
    test -w "$target"
    test ! -L "$target"
    printf 'input { touchpad { off; }; }\n' > "$target"
    cp "$target" expected
    bash ${../scripts/initialize-niri-touchpad.sh} "$target" "$defaults"
    cmp "$target" expected
    touch "$out"
  '';
}
