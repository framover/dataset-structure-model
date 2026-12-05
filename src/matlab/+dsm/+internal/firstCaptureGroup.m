function kind = firstCaptureGroup(pattern)
%firstCaptureGroup Where the first capture group of a regular expression sits
%
%   kind = firstCaptureGroup(pattern) is "none" when the pattern has no
%   capture group, "top" when its first capture group is not inside another
%   group, and "nested" when it is.
%
%   A capture group opens with a "(" that is not escaped, not inside a
%   bracket class and not followed by "?" (as in "(?:", "(?=", "(?!" and
%   "(?i)"). regexp returns a token only for a group that is not inside
%   another group, capturing or not, so "nested" marks a pattern whose value
%   this reader cannot extract.

    pattern = char(pattern);
    kind = "none";
    depth = 0;
    isInClass = false;
    position = 1;
    while position <= numel(pattern)
        current = pattern(position);
        if current == '\'
            position = position + 2;
            continue
        end
        if isInClass
            isInClass = current ~= ']';
        elseif current == '['
            isInClass = true;
            % "^" negates the class, and a "]" right after the opening is a literal
            if position < numel(pattern) && pattern(position+1) == '^'
                position = position + 1;
            end
            if position < numel(pattern) && pattern(position+1) == ']'
                position = position + 1;
            end
        elseif current == '('
            isCapturing = position == numel(pattern) || pattern(position+1) ~= '?';
            if isCapturing
                if depth == 0
                    kind = "top";
                else
                    kind = "nested";
                end
                return
            end
            depth = depth + 1;
        elseif current == ')'
            depth = depth - 1;
        end
        position = position + 1;
    end
end
