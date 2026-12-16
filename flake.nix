# Dovy for Nix: the binaries of the latest release of nassimus26/dovy.
#
#   nix profile install github:nassimus26/dovy-packages
#   nix run github:nassimus26/dovy-packages -- --version
#
# nix/sources.json (URLs and SHA-256 of each archive) is written by
# scripts/render-manifests.py on each release; edit that script, not the
# JSON. On Linux the binary is patched for the Nix store and finds the C
# compiler it links programs with on its PATH.
{
  description = "Dovy: compiler, build tool and language server for the Dovy language";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      sources = builtins.fromJSON (builtins.readFile ./nix/sources.json);
      systems = builtins.attrNames sources.systems;
      forAll = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAll (system: pkgs:
        let
          lib = pkgs.lib;
          source = sources.systems.${system};
          linux = pkgs.stdenv.hostPlatform.isLinux;
          dovy = pkgs.stdenv.mkDerivation {
            pname = "dovy";
            version = sources.version;
            src = pkgs.fetchurl { inherit (source) url sha256; };
            sourceRoot = source.dir;
            nativeBuildInputs = [ pkgs.makeWrapper ] ++ lib.optionals linux [ pkgs.autoPatchelfHook ];
            buildInputs = lib.optionals linux [ pkgs.stdenv.cc.cc.lib pkgs.zlib ];
            dontConfigure = true;
            dontBuild = true;
            dontStrip = true;
            installPhase = ''
              runHook preInstall
              install -Dm755 dovy $out/bin/dovy
              install -Dm644 -t $out/share/doc/dovy LICENSE-MIT LICENSE-APACHE NOTICE README.md
              runHook postInstall
            '';
            postFixup = lib.optionalString linux ''
              wrapProgram $out/bin/dovy --suffix PATH : ${lib.makeBinPath [ pkgs.stdenv.cc pkgs.binutils ]}
            '';
            meta = {
              description = "Compiler, build tool and language server for the Dovy language";
              homepage = "https://dovy.cc";
              license = with lib.licenses; [ mit asl20 ];
              sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
              platforms = systems;
              mainProgram = "dovy";
            };
          };
        in
        {
          inherit dovy;
          default = dovy;
        });
    };
}
