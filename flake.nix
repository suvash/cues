{
  description = "Elixir development environment";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.systems.url = "github:nix-systems/default";
  inputs.flake-utils = {
    url = "github:numtide/flake-utils";
    inputs.systems.follows = "systems";
  };

  outputs =
    { nixpkgs, flake-utils, ... }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
        beamPkgs = with pkgs.beam28Packages; [
          erlang
          elixir_1_19
          (elixir-ls.override { elixir = elixir_1_19; })
        ];
        nodePkgs = [
          pkgs.nodejs
        ];
      in
      {
        devShells.default = pkgs.mkShell { packages = beamPkgs ++ nodePkgs; };
      }
    );
}
