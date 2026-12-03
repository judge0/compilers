{ pkgs, pinned, packagesAt }:
entry:
let
  id = toString entry.id;
  key = entry.toolchain;
  custom = import ./custom.nix { inherit pkgs packagesAt; };
  main = custom.${key} or (pinned key);
  old = packagesAt "9d21fe813fd96afd4a08d5437186ebe438546693";
  mpi = pinned "10006";
  mpiPython = (pinned "10010").withPackages (ps: [ (ps.mpi4py.override { inherit mpi; }) ]);
  interpreter = if entry ? python_packages then
    main.withPackages (ps: map (name: ps.${name}) entry.python_packages)
  else main;
  extras = {
    "45" = [ pkgs.binutils ];
    "47" = [ old.gcc old.binutils pkgs.patchelf ];
    "56" = [ old.gcc ];
    "73" = [ pkgs.stdenv.cc ];
    "74" = [ pkgs.nodejs ];
    "79" = [ pkgs.clang pkgs.gnustep-make pkgs.gnustep-base pkgs.gnustep-libobjc ];
    "83" = [ pkgs.clang pkgs.binutils ];
    "112" = [ pkgs.jdk17 pkgs.which ];
    "94" = [ pkgs.nodejs ];
    "101" = [ pkgs.nodejs ];
    "108" = [ pkgs.stdenv.cc ];
    "10003" = [ pkgs.stdenv.cc ];
    "10009" = [ pkgs.stdenv.cc ];
    "10006" = [ (packagesAt "718895c14907b60069520b6394b4dbb6e3aa9c33").stdenv.cc pkgs.patchelf ];
    "67" = [ (packagesAt "4aa5466cbc741097218a1c494a7b832a17d1967d").stdenv.cc ];
    "69" = [ (pinned "69").stdenv.cc ];
    "10007" = [ (packagesAt "718895c14907b60069520b6394b4dbb6e3aa9c33").stdenv.cc pkgs.patchelf ];
    "10008" = [ mpiPython ];
    "10011" = [ pkgs.jq ];
  };
in if ! (entry ? toolchain) then [] else [ interpreter ] ++ (extras.${id} or [])
