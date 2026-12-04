let
  directory = ../languages;
  entries = builtins.readDir directory;
  names = builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries);
  registry = builtins.fromTOML (builtins.readFile ../languages/registry.toml);
  read = name: { compile = null; source_file = null; } //
    builtins.fromTOML (builtins.readFile (directory + "/${name}/config.toml"));
  recipes = builtins.sort (a: b: a.id < b.id) (map read names);
  byId = builtins.listToAttrs (map (name: {
    name = toString (read name).id;
    value = name;
  }) names);
in
if builtins.length names != builtins.length (builtins.attrNames byId)
then throw "Duplicate language ID"
else if byId != registry
then throw "Language ID registry does not match the recipe directories"
else recipes
