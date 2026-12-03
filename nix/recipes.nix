let
  directory = ../languages;
  entries = builtins.readDir directory;
  names = builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries);
  read = name: { compile = null; source_file = null; } //
    builtins.fromTOML (builtins.readFile (directory + "/${name}/config.toml"));
  recipes = builtins.sort (a: b: a.id < b.id) (map read names);
  ids = map (entry: builtins.toString entry.id) recipes;
  unique = builtins.listToAttrs (map (id: { name = id; value = true; }) ids);
in
if builtins.length ids != builtins.length (builtins.attrNames unique)
then throw "Duplicate language ID" else recipes
