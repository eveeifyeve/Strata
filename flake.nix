{
  description = "Nix environment for Strata";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
  };
  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      perSystem =
        {
          system,
          config,
          pkgs,
          ...
        }:
        {
          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };

          packages.engine = pkgs.callPackage ./nix/package/engine.nix { };
          packages.engine-cuda = pkgs.callPackage ./nix/package/engine.nix { cudaSupport = true; };
          packages.engine-rocm = pkgs.callPackage ./nix/package/engine.nix { rocmSupport = true; };
          devShells.default = pkgs.mkShell {
            inputsFrom = [ config.packages.engine.dev ];

            packages = [ config.packages.engine.dev ];
          };
        };
    };
}
