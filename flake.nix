{
  description = "alchemy (mbt-alchemy) — Alchemy (Infrastructure-as-Effects) for MoonBit";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/ef34387ddd751e1ab8857adf4676492d32eb24ec";
    moonbit-overlay.url = "github:moonbit-community/moonbit-overlay/0cf20613878554f111c5b2867ed9902d13ce59d4";
  };

  outputs =
    { nixpkgs, moonbit-overlay, ... }:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forEachSystem = nixpkgs.lib.genAttrs systems;
    in
    {
      devShells = forEachSystem (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          moonbitToolchain = moonbit-overlay.packages.${system}.latest or null;
        in
        {
          default = pkgs.mkShellNoCC {
            packages = [
              pkgs.git
              pkgs.curl
              pkgs.python3
              pkgs.nodejs
            ]
            ++ pkgs.lib.optionals (moonbitToolchain != null) [
              moonbitToolchain
            ];
            shellHook = ''
              echo "mbt-alchemy: moon=$(command -v moon || echo missing)"
            '';
          };
        }
      );
    };
}
