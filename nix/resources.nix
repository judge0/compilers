{ pkgs, entry, toolchains }:
let
  id = toString entry.id;
  project = framework: pkgs.writeText "Main.csproj" ''
    <Project Sdk="Microsoft.NET.Sdk">
      <PropertyGroup>
        <TargetFramework>${framework}</TargetFramework>
        <OutputType>Exe</OutputType>
        <UseSharedCompilation>false</UseSharedCompilation>
      </PropertyGroup>
    </Project>
  '';
  sources = builtins.fromJSON (builtins.readFile ./sources.json);
  nuget = builtins.fromJSON (builtins.readFile ./nunit-packages.json);
  modernSdk = builtins.elem (entry.toolchain or null) [ "20000" "20003" ];
in if id == "10021" then ''
  mkdir "$out/${id}"
  ln -s ${project "netcoreapp3.1"} "$out/${id}/Main.csproj"
'' else if builtins.elem id [ "10029" "10030" ] || modernSdk then let
  sdk = builtins.head (toolchains entry);
  root = if modernSdk then "${sdk}/share/dotnet" else if id == "10030" then "${sdk}/libexec" else sdk;
  major = if modernSdk then pkgs.lib.versions.major sdk.version else if id == "10030" then "8" else "7";
  tfm = "net${major}.0";
  symbols = [ "TRACE" "DEBUG" "NET" "NETCOREAPP" "NET${major}_0" ]
    ++ map (v: "NET${toString v}_0_OR_GREATER") (pkgs.lib.range 5 (pkgs.lib.toInt major))
    ++ map (v: "NETCOREAPP${v}_OR_GREATER") [ "1_0" "1_1" "2_0" "2_1" "2_2" "3_0" "3_1" ];
in ''
  mkdir "$out/${id}"
  compiler=(${root}/sdk/*/Roslyn/bincore/csc.dll)
  test -f "''${compiler[0]}" && test "''${#compiler[@]}" = 1
  ln -s "''${compiler[0]}" "$out/${id}/csc.dll"
  ${pkgs.lib.optionalString modernSdk ''
    echo '-define:${pkgs.lib.concatStringsSep "," symbols}' > "$out/${id}/references.rsp"
  ''}
  ${pkgs.lib.optionalString (builtins.elem id [ "20001" "20004" ]) ''
    ln -s ${root}/sdk/*/FSharp/fsi.dll "$out/${id}/fsi.dll"
    test -f "$out/${id}/fsi.dll"
  ''}
  ${pkgs.lib.optionalString (builtins.elem id [ "20002" "20005" ]) ''
    ${pkgs.unzip}/bin/unzip -jq ${pkgs.fetchurl sources.nunit5} 'lib/net10.0/*.dll' -d "$out/${id}"
    ${pkgs.unzip}/bin/unzip -jq ${pkgs.fetchurl sources.nunitlite5} lib/net10.0/nunitlite.dll -d "$out/${id}"
    ln -s ${./Runner.cs} "$out/${id}/Runner.cs"
  ''}
  for assembly in ${root}/packs/Microsoft.NETCore.App.Ref/*/ref/${tfm}/*.dll; do
    test -f "$assembly"
    printf '%s\n' "-reference:$assembly" >> "$out/${id}/references.rsp"
  done
  ln -s ${pkgs.writeText "Main.runtimeconfig.json" (builtins.toJSON {
    runtimeOptions = { inherit tfm; framework = { name = "Microsoft.NETCore.App"; version = "${major}.0.0"; }; };
  })} "$out/${id}/Main.runtimeconfig.json"
'' else if builtins.elem id [ "96" "20025" "20028" ] then let
  version = { "96" = "22.0.2"; "20025" = "27.0.1.1"; "20028" = "25.0.5.1"; }.${id};
  src = if id == "96" then sources.javafx else sources."javafx-${version}";
in ''
  mkdir "$out/${id}"
  ${pkgs.unzip}/bin/unzip -q ${pkgs.fetchurl src} -d "$out/${id}"
  mv "$out/${id}/javafx-sdk-${version}" "$out/${id}/javafx"
'' else if builtins.elem id [ "10005" "20024" "20027" ] then ''
  mkdir "$out/${id}"
  ln -s ${pkgs.fetchurl (if id == "10005" then sources.junit else sources."junit-6.1.3")} "$out/${id}/junit.jar"
'' else if id == "10011" then ''
  mkdir "$out/${id}"
  cp ${./bosque-package.json} "$out/${id}/package.json"
'' else if id == "10023" then ''
  mkdir -p "$out/${id}/packages"
  cp ${./Test.csproj} "$out/${id}/Test.csproj"
  ${pkgs.lib.concatStringsSep "\n" (pkgs.lib.mapAttrsToList (file: src: ''
    ln -s ${pkgs.fetchurl src} "$out/${id}/packages/${file}"
  '') nuget)}
'' else ""
