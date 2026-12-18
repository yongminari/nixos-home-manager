{
  description = "Unified NixOS and Home Manager Flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    zellij-rounded-bars = {
      url = "github:yongminari/zellij-rounded-bars/v0.1.4";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      # 시스템 Mesa와 glibc ABI를 맞춰 EGL 드라이버 로딩 실패를 방지합니다.
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ghostty-aurora = {
      url = "github:cmmichael/ghostty-aurora";
      flake = false;
    };

    ghostty-shaders = {
      url = "github:0xhckr/ghostty-shaders";
      flake = false;
    };

    niri-shaders = {
      url = "github:liixini/shaders";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, home-manager, noctalia, sops-nix, ... }@inputs:
    let
      system = "x86_64-linux";
      username = "yongminari"; # 중앙화된 유저명 설정. 다른 아이디로 변경하려면 이곳만 수정하면 됩니다.
      hostNames = [
        "galaxy-book"
        "ai-x1-pro"
      ];
      mkNixosConfiguration = hostName:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs username; };
          modules = [
            (./hosts + "/${hostName}/configuration.nix")
            sops-nix.nixosModules.sops

            # Home Manager를 NixOS 모듈로 통합
            home-manager.nixosModules.home-manager
            ({ ... }: {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.extraSpecialArgs = { inherit inputs username; };
              home-manager.users.${username}.imports = [ ./home.nix (./hosts + "/${hostName}/home.nix") ];
            })
          ];
        };
      mkHomeConfiguration = hostName:
        home-manager.lib.homeManagerConfiguration {
          pkgs = self.nixosConfigurations.${hostName}.pkgs;
          extraSpecialArgs = {
            inherit inputs username;
            osConfig = self.nixosConfigurations.${hostName}.config;
          };
          modules = [ ./home.nix (./hosts + "/${hostName}/home.nix") ];
        };
    in {
      # 앱 저장소에 복사한 뒤에는 앱 자체 flake.lock으로 빌드 환경을 관리합니다.
      templates.android = {
        path = ./templates/android;
        description = "Android SDK and optional NDK development shell for x86_64-linux";
      };

      # 아직 Flake가 없는 앱에서도 같은 환경으로 빌드할 수 있습니다.
      devShells.${system} =
        let
          androidShell = import ./templates/android/android-shell.nix;
          pkgs = self.nixosConfigurations.${builtins.head hostNames}.pkgs;
        in {
          android = androidShell { inherit pkgs; };
          android-ndk = androidShell { inherit pkgs; withNdk = true; };
        };

      checks.${system} = import ./checks {
        inherit self hostNames username;
        pkgs = self.nixosConfigurations.${builtins.head hostNames}.pkgs;
      };

      # NixOS 시스템 설정 (sudo nixos-rebuild switch --flake .#galaxy-book)
      nixosConfigurations = builtins.listToAttrs (map (hostName: {
        name = hostName;
        value = mkNixosConfiguration hostName;
      }) hostNames);

      # nh home switch가 현재 hostname에 맞는 NixOS 정보를 사용하도록 호스트별 출력 제공
      homeConfigurations = builtins.listToAttrs (map (hostName: {
        name = "${username}@${hostName}";
        value = mkHomeConfiguration hostName;
      }) hostNames);
    };
}
