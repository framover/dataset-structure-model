function tf = hasDynamicExpression(pattern)
%hasDynamicExpression True when a regular expression holds a MATLAB dynamic expression
%
%   regexp evaluates "(??expr)" as a nested expression and runs the MATLAB
%   command in "(??@cmd)" and "(?@cmd)", and has no option that turns this
%   off. A config file is data, so a pattern from a config must never reach
%   regexp with one of these in it.
%
%   The test is on the text: any "(??" or "(?@" whose parenthesis is not
%   escaped. A parenthesis inside a bracket class also counts, which
%   refuses a few harmless patterns and lets none through.

    withoutEscapes = regexprep(char(pattern), "\\.", "");
    tf = contains(withoutEscapes, "(??") || contains(withoutEscapes, "(?@");
end
