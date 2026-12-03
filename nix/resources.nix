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
in if id == "10021" then ''
  mkdir "$out/${id}"
  ln -s ${project "netcoreapp3.1"} "$out/${id}/Main.csproj"
'' else if builtins.elem id [ "10029" "10030" ] then let
  sdk = builtins.head (toolchains entry);
  root = if id == "10030" then "${sdk}/libexec" else sdk;
  major = if id == "10030" then "8" else "7";
  tfm = "net${major}.0";
in ''
  mkdir "$out/${id}"
  compiler=(${root}/sdk/*/Roslyn/bincore/csc.dll)
  test -f "''${compiler[0]}" && test "''${#compiler[@]}" = 1
  ln -s "''${compiler[0]}" "$out/${id}/csc.dll"
  for assembly in ${root}/packs/Microsoft.NETCore.App.Ref/*/ref/${tfm}/*.dll; do
    test -f "$assembly"
    printf '%s\n' "-reference:$assembly" >> "$out/${id}/references.rsp"
  done
  ln -s ${pkgs.writeText "Main.runtimeconfig.json" (builtins.toJSON {
    runtimeOptions = { inherit tfm; framework = { name = "Microsoft.NETCore.App"; version = "${major}.0.0"; }; };
  })} "$out/${id}/Main.runtimeconfig.json"
'' else if id == "96" then ''
  mkdir "$out/${id}"
  ${pkgs.unzip}/bin/unzip -q ${pkgs.fetchurl sources.javafx} -d "$out/${id}"
  mv "$out/${id}/javafx-sdk-22.0.2" "$out/${id}/javafx"
'' else if id == "10005" then ''
  mkdir "$out/${id}"
  ln -s ${pkgs.fetchurl sources.junit} "$out/${id}/junit.jar"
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
