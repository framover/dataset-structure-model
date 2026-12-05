function doc = readConfigJson(path)
%readConfigJson Decode a config file, refusing field names jsondecode cannot keep
%
%   doc = readConfigJson(path) returns the decoded config. It throws a
%   "schema-validation" dsm.ConfigError when a key of metadataDefinitions is
%   not a field name.
%
%   jsondecode turns the keys of metadataDefinitions into struct field
%   names and renames, without notice, a key that is not a valid one:
%   "_sid" becomes "x_sid" and a key over 63 characters is cut. The decoded
%   document then passes the schema's name pattern although the file does
%   not. Each decoded key is therefore looked up in the file text.

    arguments
        path (1,1) string
    end
    if ~isfile(path)
        error("dsm:io:FileNotFound", "File not found: %s", path)
    end
    text = fileread(path);
    doc = jsondecode(text);
    if ~(isstruct(doc) && isfield(doc, "metadataDefinitions") && isstruct(doc.metadataDefinitions))
        return
    end
    decodedKeys = string(fieldnames(doc.metadataDefinitions))';
    % a decoded key is a MATLAB identifier, so it holds no regex metacharacter
    isInFile = arrayfun(@(key) ~isempty(regexp(text, """" + key + """\s*:", "once")), decodedKeys);
    if ~all(isInFile)
        problems = "[$.metadataDefinitions] has a key that does not match ^[A-Za-z][A-Za-z0-9_]{0,62}$ (decoded as '" ...
            + decodedKeys(~isInFile) + "')";
        throw(dsm.ConfigError("schema-validation", problems))
    end
end
