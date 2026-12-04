{ pkgs, pinned, packagesAt }:
entry:
let
  id = toString entry.id;
  key = entry.toolchain;
  custom = import ./custom.nix { inherit pkgs packagesAt; };
  main = custom.${key} or (pinned key);
  old = packagesAt "9d21fe813fd96afd4a08d5437186ebe438546693";
  mpi = pinned "10008";
  mpiPython = (pinned "10010").withPackages (ps: [ (ps.mpi4py.override { inherit mpi; }) ]);
  modernMpi = pinned "20012";
  numpy = ps: ps.buildPythonPackage {
    pname = "numpy";
    version = "2.5.5";
    format = "wheel";
    src = pkgs.fetchurl {
      url = "https://files.pythonhosted.org/packages/d0/ce/ef0ca1a7dbf657a68ec52ce150cc477a7cdd8d09c7ef77662cdecbca39e4/numpy-2.5.5-cp315-cp315-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl";
      sha256 = "9c3e1ac3cd5d3329f4d38709ff4c21f0621bbe8779c094d6de8ec8347246fcdc";
    };
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    pythonImportsCheck = [ "numpy" ];
  };
  interpreter = if entry ? python_packages then
    main.withPackages (ps: map (name: if id == "20019" && name == "numpy" then numpy ps else ps.${name}) entry.python_packages)
  else if id == "20020" then main.withPackages (ps: [ (ps.mpi4py.override { mpi = modernMpi; }) ])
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
    "67" = [ (packagesAt "4aa5466cbc741097218a1c494a7b832a17d1967d").stdenv.cc ];
    "69" = [ (pinned "69").stdenv.cc ];
    "10008" = [ mpiPython ];
    "10011" = [ pkgs.jq ];
    "20012" = [ modernMpi.dev ];
    "20013" = [ modernMpi.dev ];
    "20020" = [ modernMpi ];
    "20022" = [ pkgs.stdenv.cc ];
  };
in if ! (entry ? toolchain) then [] else [ interpreter ] ++ (extras.${id} or [])
