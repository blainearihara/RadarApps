function S = schemaTable(C)
%SCHEMATABLE  Turn a cell table of parameter rows into a schema struct array.
%   S = core.scene.schemaTable(C), one row of C per parameter, columns:
%     name     field name in the parameter struct (SI units, unit suffix in the name)
%     unit     display unit of the stored value ('' for counts, flags and choices)
%     default  default value
%     min,max  allowed range (numeric rows; [] otherwise)
%     step     slider increment: sliders snap to min + k*step ([] for non-numeric rows)
%     choices  allowed strings (choice rows; {} otherwise)
%     group    panel / recompute group
%     source   where the default comes from (GetParams field, scenario file, Blaine, spec)
%     desc     one-line description (used for labels and tooltips)
S = cell2struct(C, {'name','unit','default','min','max','step','choices','group','source','desc'}, 2);
end
