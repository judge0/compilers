{ pkgs, packagesAt }:
let
  old = packagesAt "9d21fe813fd96afd4a08d5437186ebe438546693";
  sources = builtins.fromJSON (builtins.readFile ./sources.json);
  source = key: pkgs.fetchurl sources.${key};
  # Build MPI and its submission compiler against the same glibc.
  mpiPackages = packagesAt "718895c14907b60069520b6394b4dbb6e3aa9c33";
  mpiStdenv = mpiPackages.overrideCC mpiPackages.stdenv mpiPackages.gcc8;
  mpi = mpiStdenv.mkDerivation rec {
    pname = "openmpi";
    version = "3.1.3";
    src = mpiPackages.fetchurl {
      url = "https://download.open-mpi.org/release/open-mpi/v3.1/openmpi-${version}.tar.bz2";
      sha256 = "1dks11scivgaskjs5955y9wprsl12wr3gn5r7wfl0l8gq03l7q4b";
    };
    nativeBuildInputs = [ mpiPackages.perl ];
    configureFlags = [ "--disable-mca-dso" "--disable-mpi-fortran"
      "CC=${mpiStdenv.cc}/bin/gcc" "CXX=${mpiStdenv.cc}/bin/g++" ];
    enableParallelBuilding = true;
    doInstallCheck = true;
    installCheckPhase = ''
      "$out/bin/mpiexec" --version | grep -F '3.1.3'
      for wrapper in mpicc mpicxx; do
        test "$("$out/bin/$wrapper" -dumpfullversion)" = '8.4.0'
      done
    '';
  };
  # Swift's Ubuntu binary links to Debian's libedit.so.2 ABI.
  swiftLibedit = pkgs.stdenv.mkDerivation {
    name = "libedit2-3.1-20191231";
    src = pkgs.fetchurl {
      url = "https://deb.debian.org/debian/pool/main/libe/libedit/libedit2_3.1-20191231-2+b1_amd64.deb";
      sha256 = "ac545f6ad10ba791aca24b09255ad1d6d943e6bc7c5511d5998e104aee51c943";
    };
    nativeBuildInputs = [ pkgs.dpkg pkgs.autoPatchelfHook ];
    buildInputs = [ old.ncurses old.libbsd ];
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      dpkg-deb -x "$src" unpacked
      mkdir -p "$out/lib"
      cp -a unpacked/usr/lib/x86_64-linux-gnu/libedit.so.2* "$out/lib/"
    '';
  };
  # Install an upstream distribution at its final store path before fixing
  # ELF interpreters, library search paths, and executable script headers.
  distribution = { key, commands, libs ? [], setup ? "", flat ? false, ignore ? [] }:
    pkgs.stdenv.mkDerivation {
      name = "judge0-${key}";
      src = source key;
      nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.unzip pkgs.makeWrapper ];
      buildInputs = [ pkgs.stdenv.cc.cc.lib pkgs.zlib ] ++ libs;
      dontConfigure = true;
      dontBuild = true;
      dontStrip = true;
      autoPatchelfIgnoreMissingDeps = ignore;
      sourceRoot = if flat then "." else null;
      installPhase = ''
        mkdir -p "$out/bin" "$out/libexec"
        cp -a . "$out/libexec/"
        cd "$out/libexec"
        ${setup}
        ${pkgs.lib.concatStringsSep "\n" (pkgs.lib.mapAttrsToList (name: path: ''
          test -f "${path}"
          ln -s "$out/libexec/${path}" "$out/bin/${name}"
        '') commands)}
      '';
    };
  jdk = key: distribution {
    inherit key;
    commands = { java = "bin/java"; javac = "bin/javac"; };
    libs = with old; [ alsaLib fontconfig freetype xorg.libX11 xorg.libXext xorg.libXrender xorg.libXtst xorg.libXi ];
    setup = ''addAutoPatchelfSearchPath "$out/libexec/lib/server"'';
  };
  dotnet3 = version: old.dotnetCorePackages.sdk_3_1.overrideAttrs (_: {
    inherit version;
    name = "dotnet-sdk-${version}";
    src = source "dotnet-${version}";
  });
  typescript = version: pkgs.stdenvNoCC.mkDerivation {
    name = "typescript-${version}";
    src = source "typescript-${version}";
    nativeBuildInputs = [ pkgs.nodejs ];
    installPhase = ''
      mkdir -p "$out/bin" "$out/lib"
      cp -r bin lib "$out/lib/"
      ln -s "$out/lib/bin/tsc" "$out/bin/tsc"
    '';
  };
  pypy = version: distribution {
    key = "pypy-${version}";
    commands.pypy = if version == "2.7" then "bin/pypy" else "bin/pypy3";
    libs = [ pkgs.bzip2 pkgs.expat pkgs.libffi pkgs.xz pkgs.sqlite pkgs.openssl
             old.libffi old.openssl old.xorg.libXft old.xorg.libX11 old.freetype ];
    ignore = [ "libtcl8.6.so" "libtk8.6.so" ];
  };
in {
  "10006" = mpi;
  "10007" = mpi;
  "46" = old.stdenv.mkDerivation {
    name = "bash-5.0";
    src = source "bash";
    configureFlags = [ "--without-bash-malloc" ];
  };
  "47" = old.stdenv.mkDerivation {
    name = "freebasic-1.07.1";
    src = pkgs.fetchurl {
      url = "https://github.com/freebasic/fbc/releases/download/1.07.1/FreeBASIC-1.07.1-source-bootstrap.tar.xz";
      sha256 = "3c3419b476ede4cb3cfa221bd17922a0b22871a60dca587183dbe583cf20a1d6";
    };
    buildInputs = [ old.ncurses old.libffi old.gpm ];
    buildPhase = ''make -j"$NIX_BUILD_CORES" bootstrap-minimal prefix="$out"'';
    installPhase = ''
      mkdir -p "$out/bin" "$out/include/freebasic" "$out/lib/freebasic"
      cp bin/fbc "$out/bin/"
      cp -r inc/. "$out/include/freebasic/"
      cp -r lib/freebasic/. "$out/lib/freebasic/"
    '';
  };
  "51" = old.mono6.overrideAttrs (_: { version = "6.6.0.161"; name = "mono-6.6.0.161"; src = source "mono"; });
  "56" = distribution { key = "dmd"; commands.dmd = "linux/bin64/dmd"; setup = "rm -rf linux/*32"; };
  "58" = old.erlangR22.overrideAttrs (_: { name = "erlang-22.2"; version = "22.2"; src = source "erlang"; });
  "61" = old.haskell.compiler.ghc881;
  "62" = jdk "jdk13";
  "10004" = (jdk "jdk14").overrideAttrs (_: {
    doInstallCheck = true;
    installCheckPhase = ''
      "$out/bin/java" --version
      "$out/bin/javac" --version
      "$out/bin/java" --version | grep -E '^openjdk 14\.0\.1( |$)'
      test "$("$out/bin/javac" --version)" = 'javac 14.0.1'
    '';
  });
  "65" = (packagesAt "acfe7e0dbce1a1fab9dc040026e7720e955dd956").ocaml-ng.ocamlPackages_4_09.ocaml;
  "74" = typescript "3.7.4";
  "79" = pkgs.clang;
  "83" = distribution {
    key = "swift";
    commands.swiftc = "usr/bin/swiftc";
    libs = with old; [ ncurses5 libxml2 curl icu openssl sqlite swiftLibedit libuuid libbsd python27 ];
    setup = ''addAutoPatchelfSearchPath "$out/libexec/usr/lib/swift/linux"'';
  };
  "84" = pkgs.stdenvNoCC.mkDerivation {
    name = "mono-basic-4.7";
    src = source "vbnc";
    nativeBuildInputs = [ pkgs.makeWrapper ];
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      mkdir -p "$out/bin" "$out/lib/vbnc"
      cp class/lib/bootstrap/{vbnc.exe,vbnc.rsp,*.dll} "$out/lib/vbnc/"
      makeWrapper ${old.mono}/bin/mono "$out/bin/vbnc" \
        --add-flags "$out/lib/vbnc/vbnc.exe /sdkpath:${old.mono}/lib/mono/4.5-api" \
        --prefix MONO_PATH : "$out/lib/vbnc"
      makeWrapper ${old.mono}/bin/mono "$out/bin/mono" --prefix MONO_PATH : "$out/lib/vbnc"
      "$out/bin/vbnc" /help | grep -F '0.0.0.5943'
    '';
  };
  "86" = pkgs.writeShellScriptBin "clojure" ''
    exec ${pkgs.jdk17}/bin/java -cp ${pkgs.lib.concatStringsSep ":" (map (key: toString (source key)) [ "clojure" "spec.alpha" "core.specs.alpha" ])} clojure.main "$@"
  '';
  "87" = dotnet3 "3.1.202";
  "90" = distribution { key = "dart"; commands.dart = "bin/dart"; };
  "94" = typescript "5.0.3";
  "112" = distribution {
    key = "scala3";
    commands = { scala = "bin/scala"; scalac = "bin/scalac"; };
    setup = ''
      substituteInPlace bin/common --replace-fail 'which java' '${pkgs.which}/bin/which java'
    '';
  };
  "10003" = distribution { key = "c3c"; commands.c3c = "c3c"; };
  "10009" = distribution { key = "nim"; commands.nim = "bin/nim"; };
  "10011" = import ./bosque.nix { inherit pkgs; };
  "10021" = dotnet3 "3.1.406";
  "10026" = pypy "2.7";
  "10027" = pypy "3.9";
  "10028" = pypy "3.10";
  "20021" = pypy "3.12";
  "20023" = jdk "jdk27";
  "20014" = pkgs.wrapCCWith {
    cc = pkgs.stdenv.mkDerivation {
      pname = "clang";
      version = "23.1.7";
      src = source "clang-23.1.7";
      nativeBuildInputs = [ pkgs.autoPatchelfHook pkgs.zstd ];
      buildInputs = with pkgs; [ stdenv.cc.cc.lib zlib zstd libxml2 ncurses ];
      dontUnpack = true;
      dontBuild = true;
      dontConfigure = true;
      installPhase = ''
        mkdir -p "$out"
        zstd --long=30 -dc "$src" | tar -x -C "$out" --strip-components=1 --wildcards \
          '*/bin/clang' '*/bin/clang-23' '*/bin/clang++' '*/lib/clang/23/*'
      '';
      passthru = { isClang = true; langCC = true; };
    };
  };
  "10030" = (distribution {
    key = "dotnet-8.0.302"; flat = true;
    commands.dotnet = "dotnet";
    libs = with pkgs; [ openssl libunwind libuuid curl lttng-ust_2_12 ];
    setup = ''addAutoPatchelfSearchPath "$out/libexec/host/fxr"'';
  }).overrideAttrs (_: {
    postFixup = ''
      # .NET loads ICU and OpenSSL on demand; neither is an ELF dependency.
      rm "$out/bin/dotnet"
      makeWrapper "$out/libexec/dotnet" "$out/bin/dotnet" \
        --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath [ pkgs.icu pkgs.openssl ]}
    '';
  });
}
