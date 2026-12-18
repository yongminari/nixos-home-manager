{
  description = "Android project development environment";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
        };
      };
    in {
      devShells.${system}.default = import ./android-shell.nix {
        inherit pkgs;
        withNdk = true; # Java·Kotlin만 빌드하면 false로 바꿉니다.
      };
    };
}
