{ language ? "all" }:

let
  packagesAt = rev: import (builtins.fetchTarball {
    url = "https://codeload.github.com/NixOS/nixpkgs/tar.gz/${rev}";
  }) {
    system = "x86_64-linux";
    config = { allowUnfree = true; allowInsecurePredicate = _: true; };
    overlays = [];
  };
  pkgs = packagesAt "ee09932cedcef15aaf476f9343d1dea2cb77e261";
  inherit (pkgs) lib;
  pins = builtins.fromJSON (builtins.readFile ./nix/pins.json);
  pinned = key: let
    pin = pins.${key};
    package = lib.getAttrFromPath (lib.splitString "." pin.attr) (packagesAt pin.rev);
  in if (toString (lib.getVersion package)) == pin.version then package else
    throw "${pin.attr}: expected ${pin.version}, got ${lib.getVersion package}";
  toolchains = import ./nix/toolchains.nix { inherit pkgs pinned packagesAt; };
  definitions = import ./nix/recipes.nix;
  selected = builtins.filter (entry: language == "all" || language == toString entry.id) definitions;

  buildEntry = entry: let
    id = toString entry.id;
    tools = toolchains entry;
    basicPackages = packagesAt "9d21fe813fd96afd4a08d5437186ebe438546693";
    gtest = if builtins.elem entry.id [20011 20017] then
      (packagesAt pins."20008".rev).gtest
    else (packagesAt "43bd6a318e151cc724dd5071d8bf0e78d7b579da").gtest;
    command = phase: let body = entry.${phase}; in if body == null then null else
      toString (pkgs.writeShellScript "judge0-${id}-${phase}" ''
        set -eu
        # Isolate command revision 2.
        export PATH=${lib.makeBinPath tools}:/usr/bin:/bin
        export HOME=/tmp LANG=C.UTF-8 DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
        ${lib.optionalString (entry.id == 47) ''
          ncurses=${lib.getLib basicPackages.ncurses}/lib
          loader=${basicPackages.stdenv.cc.bintools.dynamicLinker}
        ''}
        ${lib.optionalString (entry.id == 67) ''
          fpc_libs=${lib.getLib (packagesAt "4aa5466cbc741097218a1c494a7b832a17d1967d").stdenv.cc.cc}/lib
          fpc_bin=${(packagesAt "4aa5466cbc741097218a1c494a7b832a17d1967d").stdenv.cc.bintools}/bin
        ''}
        ${lib.optionalString (builtins.elem entry.id [10012 10015 20011 20017]) ''
          gtest_include=${gtest.dev}/include
          gtest_lib=${gtest}/lib
        ''}
        ${lib.optionalString (builtins.elem entry.id [79 20016]) ''
          gnustep_headers=${pkgs.gnustep-base.dev}/include
          base_libs=${pkgs.gnustep-base.lib}/lib
          objc_libs=${pkgs.gnustep-libobjc}/lib
          objc_headers=${pkgs.gnustep-libobjc}/include
        ''}
        ${lib.optionalString (entry.id == 20016) ''
          base_dependencies=$(${pkgs.patchelf}/bin/patchelf --print-rpath "$base_libs/libgnustep-base.so")
        ''}
        ${lib.optionalString (entry.id == 112) ''
          export JAVA_HOME=${pkgs.jdk17}
        ''}
        profile=/usr/local/share/judge0/languages/${id}
        ${body}
      '');
  in {
    inherit (entry) id name source_file;
    compile_cmd = command "compile";
    run_cmd = command "run";
  };
  catalog = pkgs.writeText "languages.json" (builtins.toJSON (map buildEntry selected));
in
assert lib.assertMsg (selected != []) "Unknown language ID ${language}";
pkgs.runCommand "judge0-languages-${language}" {} ''
  mkdir -p "$out"
  ln -s ${catalog} "$out/languages.json"
  ${lib.concatMapStringsSep "\n" (entry: lib.optionalString (entry ? version_check) ''
    (
      export PATH=${lib.makeBinPath (toolchains entry)}:$PATH HOME="$TMPDIR"
      ${entry.version_check}
    )
  '') selected}
  ${lib.concatMapStringsSep "\n" (entry: import ./nix/resources.nix { inherit pkgs entry toolchains; }) selected}
''
