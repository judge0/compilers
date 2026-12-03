{ pkgs }:
let
  src = builtins.fetchTarball "https://codeload.github.com/microsoft/BosqueLanguage/tar.gz/74f496b40e2d0739db40f8c036f8810172565e15";
  lock = builtins.fromJSON (builtins.readFile "${src}/impl/package-lock.json");
  modules = removeAttrs lock.packages [ "" ];
in pkgs.stdenv.mkDerivation {
  name = "bosque-74f496b";
  inherit src;
  sourceRoot = "source/impl";
  nativeBuildInputs = [ pkgs.nodejs pkgs.makeWrapper ];
  buildPhase = ''
    ${pkgs.lib.concatStringsSep "\n" (pkgs.lib.mapAttrsToList (path: dep: ''
      mkdir -p ${path}
      tar xzf ${pkgs.fetchurl { url = dep.resolved; hash = dep.integrity; }} --strip-components=1 -C ${path}
    '') modules)}
    node node_modules/typescript/bin/tsc -p tsconfig.json
    node build/resource_copy.js
    substituteInPlace build/interpreter_build.js --replace-fail '-Werror' '-Wno-error'
    node build/interpreter_build.js release
  '';
  installPhase = ''
    mkdir -p "$out/libexec" "$out/bin"
    cp -r bin build node_modules "$out/libexec/"
    makeWrapper ${pkgs.nodejs}/bin/node "$out/bin/bosque" --add-flags "$out/libexec/bin/cmd/bosque.js"
  '';
}
