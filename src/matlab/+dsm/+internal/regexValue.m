function value = regexValue(text, pattern)
%regexValue Text a regex rule extracts: the first capture group, else the whole match
%
%   value is "" when the pattern does not match and when the extracted text
%   is empty: a group that took no part in the match, a group that captured
%   nothing, or a whole match of length zero. A rule with no text yields no
%   value.

    text = char(text);
    pattern = char(pattern);
    value = "";
    dsm.internal.assertStaticPattern(pattern)
    if ~dsm.internal.matchesPattern(text, pattern)
        return
    end
    if dsm.internal.firstCaptureGroup(pattern) ~= "none"
        % regexp returns no token at all when the pattern's only group is
        % absent, and an empty token when an absent group has neighbours
        tokens = regexp(text, pattern, "tokens", "once", "emptymatch");
        if ~isempty(tokens)
            value = string(tokens{1});
        end
    else
        value = string(regexp(text, pattern, "match", "once", "emptymatch"));
    end
end
