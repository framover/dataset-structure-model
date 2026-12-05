function [parts, problem] = valueFormatParts(format)
%valueFormatParts Split a valueFormat into its tokens and literals
%
%   [parts, problem] = valueFormatParts(format) returns a struct array with
%   the fields Kind ("token" or "literal") and Text, in the order of the
%   format. A quoted literal is returned without its quotes.
%
%   problem is "" for a format inside the portable subset. Otherwise it
%   states why the format is outside it: a letter that is not a token and
%   not quoted, an unclosed or empty quote, no token at all, or two tokens
%   for one component.

    format = char(format);
    % longest first, so that yyyy is read before yy and MMM before MM
    tokenNames = ["yyyy", "MMM", "yy", "MM", "dd", "HH", "mm", "ss"];
    parts = struct("Kind", {}, "Text", {});
    problem = "";
    position = 1;
    while position <= numel(format) && problem == ""
        rest = format(position:end);
        % startsWith with several patterns answers for all of them at once
        isAtStart = arrayfun(@(name) startsWith(rest, name), tokenNames);
        tokenName = tokenNames(find(isAtStart, 1));
        if rest(1) == ''''
            closing = find(rest(2:end) == '''', 1);
            if isempty(closing)
                problem = "a quote is not closed";
            elseif closing == 1
                problem = "'' holds no text";
            else
                parts(end+1) = struct("Kind", "literal", "Text", rest(2:closing)); %#ok<AGROW>
                position = position + closing + 1;
            end
        elseif ~isempty(tokenName)
            parts(end+1) = struct("Kind", "token", "Text", char(tokenName)); %#ok<AGROW>
            position = position + strlength(tokenName);
        elseif isAsciiLetter(rest(1))
            problem = sprintf("the letter '%s' is not a token; put literal letters in single quotes", rest(1));
        else
            parts(end+1) = struct("Kind", "literal", "Text", rest(1)); %#ok<AGROW>
            position = position + 1;
        end
    end
    if problem ~= ""
        return
    end
    isToken = string({parts.Kind}) == "token";
    components = arrayfun(@(part) dsm.internal.valueFormatComponent(part.Text), parts(isToken));
    [uniqueComponents, ~, groupIndex] = unique(components);
    counts = accumarray(groupIndex(:), 1);
    if isempty(components)
        problem = "it holds no token";
    elseif any(counts > 1)
        repeated = sort(uniqueComponents(counts > 1));
        problem = sprintf("it sets the %s more than once", repeated(1));
    end
end

function tf = isAsciiLetter(character)
    tf = (character >= 'A' && character <= 'Z') || (character >= 'a' && character <= 'z');
end
