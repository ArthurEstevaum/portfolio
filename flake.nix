{
  description = "Portfólio do Estevão";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
      forAll = f: nixpkgs.lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});
    in {
      devShells = forAll (pkgs:
        let beam = pkgs.beam.packages.erlang_27; in {
          default = pkgs.mkShell {
            packages = [ beam.elixir_1_17 beam.erlang pkgs.sqlite pkgs.libwebp pkgs.nodejs ]
              ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.inotify-tools;
            shellHook = ''
              export MIX_HOME=$PWD/.nix-mix
              export HEX_HOME=$PWD/.nix-hex
              export ERL_AFLAGS="-kernel shell_history enabled"
            '';
          };
        });
    };
}
