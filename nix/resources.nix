{ pkgs, entry, pinned }:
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
  frameworks = { "10021" = "netcoreapp3.1"; "10030" = "net8.0"; };
  sources = builtins.fromJSON (builtins.readFile ./sources.json);
  nuget = builtins.fromJSON (builtins.readFile ./nunit-packages.json);
in if frameworks ? ${id} then ''
  mkdir "$out/${id}"
  ln -s ${project frameworks.${id}} "$out/${id}/Main.csproj"
'' else if id == "10029" then let
  sdk = pinned entry.toolchain;
in ''
  mkdir "$out/${id}"
  ln -s ${sdk}/sdk/${sdk.version}/Roslyn/bincore/csc.dll "$out/${id}/csc.dll"
  for assembly in ${sdk}/packs/Microsoft.NETCore.App.Ref/*/ref/net7.0/*.dll; do
    test -f "$assembly"
    printf '%s\n' "-reference:$assembly" >> "$out/${id}/references.rsp"
  done
  ln -s ${pkgs.writeText "Main.runtimeconfig.json" (builtins.toJSON {
    runtimeOptions = { tfm = "net7.0"; framework = { name = "Microsoft.NETCore.App"; version = "7.0.0"; }; };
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
