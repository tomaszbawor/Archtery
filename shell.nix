{ pkgs ? import <nixpkgs> {} }:

let
  version = "0.0.29";
  blood = pkgs.stdenvNoCC.mkDerivation {
    pname = "blood";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/anomalyco/blood/releases/download/v${version}/blood-${version}-linux-x86_64.tar.gz";
      hash = "sha256-m3lTfWCWdHl56h1j2SoUqs1KBBq44bTG6OdDKatCEIM=";
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    dontUnpack = true;
    # Blood looks for std-store and share next to its executable.
    installPhase = ''
      mkdir -p "$out/bin"
      tar -xzf "$src" -C "$out/bin" blood std-store share LICENSE
    '';
    meta.platforms = [ "x86_64-linux" ];
  };
in pkgs.mkShell {
  packages = [ blood pkgs.clang ];
}
