function value = coerceValue(value, definition, rule)
%coerceValue Type a raw extracted value per the definition's dataType; [] when it cannot be typed
%
%   Dates, times and datetimes are parsed with the rule's valueFormat (LDML,
%   which datetime reads natively) and returned as ISO 8601 strings. A
%   two-digit year (yy) is placed in 1969-2068, the window Python's strptime
%   uses, so both readers give the same date; datetime's default pivot would
%   move with the current year.
%
%   Integer text is an optional sign and ASCII digits, and an integer lies
%   within +/-(2^53 - 1), the range a double holds exactly. Number text is
%   an optional sign, digits with an optional fraction (or a fraction
%   alone) and an optional exponent.

    dataType = string(dsm.internal.getField(definition, "dataType", "string"));
    try
        switch dataType
            case {"date", "time", "datetime"}
                format = string(dsm.internal.getField(rule, "valueFormat", ""));
                if (ischar(value) || isstring(value)) && format ~= ""
                    parsed = datetime(char(value), "InputFormat", char(format), "PivotYear", 1969);
                    switch dataType
                        case "date"
                            parsed.Format = "yyyy-MM-dd";
                        case "time"
                            parsed.Format = "HH:mm:ss";
                        otherwise
                            parsed.Format = "yyyy-MM-dd'T'HH:mm:ss";
                    end
                    value = string(parsed);
                else
                    value = string(value);
                end
            case "integer"
                value = toNumber(value, "[+-]?[0-9]+");
                maxSafeInteger = 2^53 - 1;
                if ~isempty(value) && (mod(value, 1) ~= 0 || abs(value) > maxSafeInteger)
                    value = [];
                end
            case "number"
                value = toNumber(value, "[+-]?(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?");
            case "boolean"
                if ~islogical(value)
                    value = ismember(lower(strtrim(string(value))), ["true", "1", "yes"]);
                end
            otherwise
                if ischar(value) || isstring(value)
                    value = string(value);
                end
        end
    catch
        value = [];
    end
end

function value = toNumber(value, textPattern)
%toNumber The finite real number a raw value stands for, or [] when it is none
%
%   Text must match textPattern from its first to its last character.
%   str2double alone accepts more than other readers can: a comma as a
%   thousands separator ("1,5" is 15), hexadecimal, "nan", "inf" and
%   complex numbers.

    if ischar(value) || isstring(value)
        text = char(value);
        if isempty(text) || ~isequal(regexp(text, "^" + textPattern, "match", "once"), text)
            value = [];
            return
        end
        value = str2double(text);
    elseif ~(isnumeric(value) && isscalar(value) && isreal(value))
        value = [];
        return
    end
    value = double(value);
    if ~isfinite(value)
        value = [];
    end
end
