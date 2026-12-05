function component = valueFormatComponent(tokenName)
%valueFormatComponent The date or time component a valueFormat token sets
    switch string(tokenName)
        case {"yyyy", "yy"}
            component = "year";
        case {"MM", "MMM"}
            component = "month";
        case "dd"
            component = "day";
        case "HH"
            component = "hour";
        case "mm"
            component = "minute";
        case "ss"
            component = "second";
        otherwise
            error("dsm:internal:UnknownValueFormatToken", "'%s' is not a valueFormat token.", tokenName)
    end
end
