function root = fromDirectory(dataLocation, rootStoragePath, directory)
%fromDirectory Snapshot a real directory tree into a listing root
%
%   root = dsm.listing.fromDirectory(dataLocation, rootStoragePath, directory)
%   lists every folder and file under directory, which may be absolute or
%   relative to the current folder. Entries are relative to directory, use
%   "/" and end in "/" for a folder. Hidden entries are included; the
%   config's excludePatterns decide what to skip.

    arguments
        dataLocation (1,1) string
        rootStoragePath (1,1) string
        directory (1,1) string
    end
    if ~isfolder(directory)
        error("dsm:listing:NotADirectory", "%s is not a directory", directory)
    end
    found = dir(fullfile(directory, "**", "*"));
    % dir reports every folder as an absolute path, whatever form directory
    % has; the "." entry of the listing's own top folder is that path for
    % directory itself
    isTopFolder = string({found.name}) == "." & cellfun(@numel, {found.folder}) == min(cellfun(@numel, {found.folder}));
    base = found(find(isTopFolder, 1)).folder;
    found = found(~ismember({found.name}, {'.', '..'}));
    entries = cell(1, numel(found));
    for i = 1:numel(found)
        relativeFolder = strrep(found(i).folder(numel(base) + 1:end), filesep, "/");
        relativeFolder = regexprep(relativeFolder, "^/", "");
        if relativeFolder ~= ""
            relativeFolder = relativeFolder + "/";
        end
        entry = relativeFolder + string(found(i).name);
        if found(i).isdir
            entry = entry + "/";
        end
        entries{i} = char(entry);
    end
    root = dsm.Listing.makeRoot(dataLocation, rootStoragePath, entries);
end
