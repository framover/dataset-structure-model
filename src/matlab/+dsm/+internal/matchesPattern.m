function tf = matchesPattern(text, pattern)
%matchesPattern True when the regular expression matches anywhere in the text
%
%   A match of length zero counts: a lookahead such as "^(?!sub-)" matches
%   without consuming a character. regexp reports such a match only with
%   the "emptymatch" option.

    dsm.internal.assertStaticPattern(pattern)
    tf = ~isempty(regexp(char(text), char(pattern), "start", "once", "emptymatch"));
end
