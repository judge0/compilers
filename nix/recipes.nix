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
  catalog = builtins.fromJSON (builtins.readFile ../languages.json);
  ids = map (row: row.id) catalog;
  valid = row: builtins.attrNames row == [ "compile_cmd" "id" "is_archived" "name" "run_cmd" "source_file" ]
    && builtins.isInt row.id && builtins.isString row.name && builtins.isBool row.is_archived
    && builtins.all (value: value == null || builtins.isString value) [ row.source_file row.compile_cmd row.run_cmd ];
  active = entry: let prefix = "/usr/local/share/judge0/languages/${toString entry.id}"; in {
    inherit (entry) id name source_file;
    is_archived = false;
    compile_cmd = if entry.compile == null then null else "${prefix}/compile";
    run_cmd = "${prefix}/run";
  };
in
if builtins.length names != builtins.length (builtins.attrNames byId)
then throw "Duplicate language ID"
else if byId != registry
then throw "Language ID registry does not match the recipe directories"
else if !(builtins.all valid catalog) || ids != builtins.sort builtins.lessThan ids
  || builtins.length ids != builtins.length (builtins.attrNames (builtins.groupBy toString ids))
then throw "languages.json must contain six fields per row and unique IDs in numeric order"
else if builtins.filter (row: !row.is_archived) catalog != map active recipes
then throw "Active entries in languages.json must match the recipes and their wrapper paths"
else recipes
