function value = parseTemporal(text, format, dataType)
%parseTemporal Parse text with a valueFormat into an ISO 8601 string
%
%   value = parseTemporal(text, format, dataType) returns "yyyy-MM-dd" for
%   a date, "HH:mm:ss" for a time and "yyyy-MM-dd'T'HH:mm:ss" for a
%   datetime, or [] when the format is not portable, the text does not match
%   it from its first to its last character, or the values are not a date
%   and time that exists.
%
%   A component the format does not set is year 1900, month 1, day 1,
%   00:00:00. A two-digit year lies in 1969-2068. Month names are the
%   English three-letter abbreviations, in any letter case.
%
%   datetime is not used for parsing: it accepts text the format does not
%   describe (a two-digit year for yyyy, surrounding spaces), reads tokens
%   outside the portable subset, and carries out-of-range values over into
%   the next month or day.

    value = [];
    [parts, problem] = dsm.internal.valueFormatParts(format);
    if problem ~= ""
        return
    end
    text = char(text);
    % The groups stay at the top level of the expression: regexp returns no
    % token for a group inside another group.
    [groups, matched] = regexp(text, "^" + formatRegex(parts) + "$", "tokens", "match", "once");
    if isempty(matched) || ~isequal(matched, text)
        return
    end

    monthNames = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
    fields = struct("year", 1900, "month", 1, "day", 1, "hour", 0, "minute", 0, "second", 0);
    tokenNames = string({parts(string({parts.Kind}) == "token").Text});
    for i = 1:numel(tokenNames)
        raw = string(groups{i});
        switch tokenNames(i)
            case "MMM"
                number = find(monthNames == lower(raw), 1);
                if isempty(number)
                    return
                end
            case "yy"
                number = str2double(raw);
                firstYearOfWindow = 69;
                if number >= firstYearOfWindow
                    number = number + 1900;
                else
                    number = number + 2000;
                end
            otherwise
                number = str2double(raw);
        end
        fields.(dsm.internal.valueFormatComponent(tokenNames(i))) = number;
    end
    if ~isExistingDateTime(fields)
        return
    end

    dateText = sprintf("%04d-%02d-%02d", fields.year, fields.month, fields.day);
    timeText = sprintf("%02d:%02d:%02d", fields.hour, fields.minute, fields.second);
    switch string(dataType)
        case "date"
            value = string(dateText);
        case "time"
            value = string(timeText);
        otherwise
            value = string(dateText) + "T" + string(timeText);
    end
end

function regex = formatRegex(parts)
%formatRegex The expression the whole text must match, one group per token
%
%   yyyy is four digits, yy two, MMM three letters. A two-letter numeric
%   token is exactly two digits when a digit can stand directly before or
%   after it (another numeric token, or a digit in a literal), because
%   nothing else says where it ends. Otherwise it is one or two digits.

    regex = "";
    for i = 1:numel(parts)
        text = parts(i).Text;
        if string(parts(i).Kind) == "literal"
            regex = regex + string(regexptranslate("escape", text));
        elseif string(text) == "yyyy"
            regex = regex + "([0-9]{4})";
        elseif string(text) == "yy"
            regex = regex + "([0-9]{2})";
        elseif string(text) == "MMM"
            regex = regex + "([A-Za-z]{3})";
        elseif isDigitNextTo(parts, i, -1) || isDigitNextTo(parts, i, 1)
            regex = regex + "([0-9]{2})";
        else
            regex = regex + "([0-9]{1,2})";
        end
    end
end

function tf = isDigitNextTo(parts, index, side)
    neighbour = index + side;
    if neighbour < 1 || neighbour > numel(parts)
        tf = false;
    elseif string(parts(neighbour).Kind) == "token"
        tf = string(parts(neighbour).Text) ~= "MMM";
    elseif side == 1
        tf = isstrprop(parts(neighbour).Text(1), "digit");
    else
        tf = isstrprop(parts(neighbour).Text(end), "digit");
    end
end

function tf = isExistingDateTime(fields)
    lastYear = 9999;
    tf = fields.year >= 1 && fields.year <= lastYear ...
        && fields.month >= 1 && fields.month <= 12 ...
        && fields.hour <= 23 && fields.minute <= 59 && fields.second <= 59;
    tf = tf && fields.day >= 1 && fields.day <= eomday(fields.year, fields.month);
end
