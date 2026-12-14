{
  description = "Portfólio do Estevão";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
      linuxSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = ss: f: lib.genAttrs ss (s: f nixpkgs.legacyPackages.${s});

      # Elixir 1.17 on OTP 27, the same pair the devShell uses.
      beamFor = pkgs:
        pkgs.beam.packages.erlang_27.overrideScope (final: prev: { elixir = prev.elixir_1_17; });
    in {
      devShells = forAll systems (pkgs:
        let beam = beamFor pkgs; in {
          default = pkgs.mkShell {
            packages = [
              beam.elixir
              beam.erlang
              pkgs.sqlite
              pkgs.libwebp
              pkgs.nodejs
              pkgs.esbuild
              pkgs.tailwindcss_4
            ] ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.inotify-tools;
            shellHook = ''
              export MIX_HOME=$PWD/.nix-mix
              export HEX_HOME=$PWD/.nix-hex
              export ERL_AFLAGS="-kernel shell_history enabled"
              export MIX_ESBUILD_PATH=${pkgs.esbuild}/bin/esbuild
              export MIX_TAILWIND_PATH=${pkgs.tailwindcss_4}/bin/tailwindcss
            '';
          };
        });

      packages = forAll linuxSystems (pkgs:
        let
          beam = beamFor pkgs;
          pname = "portfolio";
          version = "0.1.0";

          src = lib.fileset.toSource {
            root = ./.;
            fileset = lib.fileset.unions [
              ./mix.exs
              ./mix.lock
              ./config
              ./lib
              ./priv
              ./rel
              (lib.fileset.difference ./assets (lib.fileset.maybeMissing ./assets/node_modules))
            ];
          };

          mixFodDeps = beam.fetchMixDeps {
            pname = "${pname}-mix-deps";
            inherit version;
            src = lib.fileset.toSource {
              root = ./.;
              fileset = lib.fileset.unions [ ./mix.exs ./mix.lock ./config ];
            };
            hash = "sha256-/4B3Vg+T3TL6ncS3TTN0ZgHSDBNqIwhRSdKKju0U98U=";
          };

          # assets/node_modules (three) from package-lock.json, fetched by hash.
          nodeModules = pkgs.importNpmLock.buildNodeModules {
            npmRoot = ./assets;
            nodejs = pkgs.nodejs;
          };

          release = beam.mixRelease {
            inherit pname version src mixFodDeps;

            # Asset paths are passed only to these commands: as derivation env
            # they would end up in the release's sys.config and drag esbuild and
            # tailwind into the runtime closure.
            postBuild = ''
              ln -sfn ${nodeModules}/node_modules assets/node_modules
              export MIX_ESBUILD_PATH=${pkgs.esbuild}/bin/esbuild
              export MIX_TAILWIND_PATH=${pkgs.tailwindcss_4}/bin/tailwindcss
              mix do deps.loadpaths --no-deps-check, assets.deploy
              unset MIX_ESBUILD_PATH MIX_TAILWIND_PATH
            '';

            # Distribution is off (rel/env.sh.eex), so epmd is dead weight, and
            # it is the only file linking libsystemd (~170 MiB of closure).
            postInstall = ''
              rm -f $out/erts-*/bin/epmd
            '';
          };

          image = pkgs.dockerTools.buildLayeredImage {
            name = "ghcr.io/arthurestevaum/portfolio";
            tag = "latest";
            contents = [ release pkgs.bash pkgs.coreutils pkgs.cacert ];
            # /tmp for RELEASE_TMP; /data owned by the app user so a fresh named
            # volume mounted there inherits that ownership.
            fakeRootCommands = ''
              mkdir -p tmp data
              chmod 1777 tmp
              chown 1000:1000 data
            '';
            config = {
              Cmd = [ "/bin/sh" "-c" "bin/migrate && bin/server" ];
              WorkingDir = "${release}";
              User = "1000:1000";
              ExposedPorts."4000/tcp" = { };
              Env = [
                "LANG=C.UTF-8"
                "PHX_SERVER=true"
                "HOME=/tmp"
                "RELEASE_TMP=/tmp"
                "SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
              ];
            };
          };
        in {
          default = release;
          inherit release image;
        });
    };
}
