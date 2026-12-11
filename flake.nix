{
  description = "Development environment for the mbtlint MoonBit library";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    moonbit-overlay = {
      url = "github:moonbit-community/moonbit-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, moonbit-overlay, ... }:
    let
      supportedSystems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];
      forEachSystem = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      devShells = forEachSystem (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ moonbit-overlay.overlays.default ];
          };
          moonbit = pkgs.moonbit-bin.latest;
        in
        {
          default = pkgs.mkShell {
            packages = [
              moonbit
              pkgs.time
            ];
          };
          ci = pkgs.mkShell { packages = [ moonbit ]; };
        }
      );
    };
}
