function assertStaticPattern(pattern)
%assertStaticPattern Error when a config pattern holds a MATLAB dynamic expression
%
%   Every function that passes a pattern from a config to regexp calls this
%   first. dsm.validateConfig refuses such a config with a message that
%   names the field; this check also covers a Config built without
%   validation.

    if dsm.internal.hasDynamicExpression(pattern)
        error("dsm:pattern:DynamicExpression", ...
            "The pattern '%s' contains '(??' or '(?@', which MATLAB regexp evaluates as code. " + ...
            "Remove it; dynamic expressions are outside the portable regex subset.", pattern)
    end
end
