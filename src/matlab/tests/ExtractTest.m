classdef ExtractTest < matlab.unittest.TestCase
%ExtractTest The extraction contract: slices, LDML formats, normalize, typing, validation

    properties (TestParameter)
        slice = {{"0:4", "m110"}, {"5:13", "20250510"}, {":-4", "m110-20250510-001_raw"}, ...
                 {":", "m110-20250510-001_raw.tif"}, {"-3:", "tif"}, {"9:", "0510-001_raw.tif"}, {"20:5", ""}}
        temporal = {{"yyyyMMdd", "20250523", "date", "2025-05-23"}, ...
                    {"yyyy_MM_dd", "2025_05_23", "date", "2025-05-23"}, ...
                    {"HH_mm_ss", "10_00_00", "time", "10:00:00"}, ...
                    {"yyyy-MM-dd'T'HHmmss", "2025-05-23T100000", "datetime", "2025-05-23T10:00:00"}, ...
                    {"yyMMdd", "170518", "date", "2017-05-18"}, ...
                    {"yyMMdd", "690518", "date", "1969-05-18"}, ...  % two-digit years: 1969-2068
                    {"yyMMdd", "680518", "date", "2068-05-18"}, ...
                    {"yyyy-MMM-dd", "2020-Nov-04", "date", "2020-11-04"}, ...  % MMM: English month abbreviation, any case
                    {"yyyy-MMM-dd", "2020-NOV-04", "date", "2020-11-04"}, ...
                    {"dd-MMM-yyyy'T'HH-mm-ss", "04-Nov-2020T12-46-06", "datetime", "2020-11-04T12:46:06"}, ...
                    {"yyyy-MMM-dd", "2020-nov-04", "date", "2020-11-04"}, ...
                    {"dd-MMM-yyyy", "4-Nov-2020", "date", "2020-11-04"}, ...  % one digit is accepted where no digit can touch the token
                    {"yyyy-MMM-dd", "2020-Nov-4", "date", "2020-11-04"}, ...
                    {"dd-MM-yyyy", "4-11-2020", "date", "2020-11-04"}, ...
                    {"yyyy-MM-dd", "2023-1-5", "date", "2023-01-05"}, ...
                    {"yyyy-MM", "2025-05", "date", "2025-05-01"}, ...       % a component the format does not set:
                    {"MMdd", "0523", "date", "1900-05-23"}, ...             % year 1900, month 1, day 1, 00:00:00
                    {"HH", "10", "time", "10:00:00"}, ...
                    {"yyyyMMdd", "20250523", "datetime", "2025-05-23T00:00:00"}}
        % {valueFormat, text, dataType}: the text is outside the format, so there is no value
        outsideFormat = {{"yyyyMMdd", "2023115", "date"}, ...            % MM and dd touch a numeric token: two digits each
                         {"yyyyMMdd", "202301151", "date"}, ...          % the whole text must match
                         {"HHmmss", "1230", "time"}, ...
                         {"yyyy-MM-dd", "23-01-15", "date"}, ...         % yyyy is four digits
                         {"yyyy-MM-dd", "02023-01-15", "date"}, ...
                         {"yyyy-MM-dd", "2023-01-15 ", "date"}, ...      % no surrounding whitespace
                         {"yyyy-MM-dd", "2023-01-015", "date"}, ...      % at most two digits
                         {"yyyy-MM-dd'T'HHmmss", "2023-01-15t101500", "datetime"}, ...  % a literal is matched exactly
                         {"yyyyMMdd", "20230230", "date"}, ...           % a date that does not exist
                         {"yyyyMMdd", "20231301", "date"}, ...
                         {"HHmmss", "240000", "time"}, ...
                         {"HHmmss", "236000", "time"}, ...
                         {"HHmmss", "235960", "time"}, ...
                         {"yyyyMMdd", "00000101", "date"}}               % there is no year 0
        % {valueFormat, reason}: formats outside the portable subset
        unportableFormat = {{"yyyy-M-d", "the letter 'M' is not a token"}, ...
                            {"yyyyDDD", "the letter 'D' is not a token"}, ...
                            {"yyyyMMddTHHmmss", "the letter 'T' is not a token"}, ...
                            {"yyyyMMdd'T'HHmmss.SSS", "the letter 'S' is not a token"}, ...
                            {"yyyyMMdd hh a", "the letter 'h' is not a token"}, ...
                            {"yyyy''MM", "'' holds no text"}, ...
                            {"yyyy'MM", "a quote is not closed"}, ...
                            {"--", "it holds no token"}, ...
                            {"yyyy-yy", "it sets the year more than once"}, ...
                            {"MM-MMM", "it sets the month more than once"}}
    end

    methods (Test)
        function slicesArePythonSlices(testCase, slice)
            testCase.verifyEqual(dsm.internal.applySlice("m110-20250510-001_raw.tif", slice{1}), string(slice{2}));
        end

        function ldmlFormatsParseToIso(testCase, temporal)
            definition = struct("dataType", temporal{3});
            rule = struct("valueFormat", temporal{1});
            testCase.verifyEqual(dsm.internal.coerceValue(temporal{2}, definition, rule), string(temporal{4}));
        end

        function textOutsideTheValueFormatIsNone(testCase, outsideFormat)
            value = dsm.internal.coerceValue(outsideFormat{2}, struct("dataType", outsideFormat{3}), struct("valueFormat", outsideFormat{1}));
            testCase.verifyTrue(dsm.internal.isNone(value));
        end

        function valueFormatOutsideThePortableSubsetIsRefused(testCase, unportableFormat)
            [~, problem] = dsm.internal.valueFormatParts(unportableFormat{1});
            testCase.verifySubstring(problem, unportableFormat{2});
            doc = minimalConfigDoc();
            doc.metadataDefinitions.session_date = struct("name", "session_date", "dataType", "date", "ofEntity", "session");
            mapping = num2cell(doc.dataLocations.filesystemSource.metadataMapping');
            mapping{end+1} = struct("metadataRef", "session_date", "extraction", ...
                struct("method", "substring", "pattern", "0:8", "valueFormat", unportableFormat{1}, "entityLayoutLevel", "sessions"));
            doc.dataLocations.filesystemSource.metadataMapping = mapping;
            problems = dsm.referenceProblems(doc);
            testCase.verifyTrue(any(contains(problems, unportableFormat{2})), strjoin(problems, newline));
        end

        function portableValueFormatsHaveNoProblem(testCase)
            for format = ["yyyyMMdd", "yyyy_MM_dd", "HH_mm_ss", "yyyy-MM-dd'T'HHmmss", "yyMMdd", "yyyy-MMM-dd", "ddMMyy", "yyyy-MM-dd_HHmmss", "HH:mm"]
                [~, problem] = dsm.internal.valueFormatParts(format);
                testCase.verifyEqual(problem, "", format);
            end
        end

        function unparsableTemporalIsNone(testCase)
            value = dsm.internal.coerceValue("not-a-date", struct("dataType", "date"), struct("valueFormat", "yyyyMMdd"));
            testCase.verifyTrue(dsm.internal.isNone(value));
            value = dsm.internal.coerceValue("2020-Nvo-04", struct("dataType", "date"), struct("valueFormat", "yyyy-MMM-dd"));
            testCase.verifyTrue(dsm.internal.isNone(value));
            value = dsm.internal.coerceValue("2020-November-04", struct("dataType", "date"), struct("valueFormat", "yyyy-MMM-dd"));
            testCase.verifyTrue(dsm.internal.isNone(value));
        end

        function normalizeModes(testCase)
            testCase.verifyEqual(dsm.internal.normalizeValue("sub-m110", struct("normalize", "strip_prefix", "normalizePattern", "sub-")), "m110");
            testCase.verifyEqual(dsm.internal.normalizeValue("m110.raw", struct("normalize", "strip_suffix", "normalizePattern", ".raw")), "m110");
            testCase.verifyEqual(dsm.internal.normalizeValue("  AB ", struct("normalize", "trim")), "AB");
            testCase.verifyEqual(dsm.internal.normalizeValue("AB", struct("normalize", "lowercase")), "ab");
            testCase.verifyEqual(dsm.internal.normalizeValue("ab", struct()), "ab");
        end

        function integerTyping(testCase)
            testCase.verifyEqual(dsm.internal.coerceValue("7", struct("dataType", "integer"), struct()), 7);
            testCase.verifyTrue(dsm.internal.isNone(dsm.internal.coerceValue("7.5", struct("dataType", "integer"), struct())));
            testCase.verifyTrue(dsm.internal.isNone(dsm.internal.coerceValue("x", struct("dataType", "number"), struct())));
        end

        function validationProblems(testCase)
            definition = struct("dataType", "string", "validation", struct("pattern", "^m\d{3}$"));
            testCase.verifyEqual(dsm.internal.validateValue("m110", definition), "");
            testCase.verifyNotEqual(dsm.internal.validateValue("x110", definition), "");
            numeric = struct("dataType", "number", "validation", struct("minimum", 0, "maximum", 10));
            testCase.verifyNotEqual(dsm.internal.validateValue(11, numeric), "");
        end

        function templateDerivesMatchPattern(testCase)
            config = dsm.Config(minimalConfigDoc());
            doc = config.Document;
            doc.metadataDefinitions.session_id.validation = struct("pattern", "^m\d{3}-\d{8}-\d{3}$");
            config = dsm.Config(doc);
            level = struct("name", "sessions", "entityType", "session", "pathComponentTemplate", "session-{session_id}");
            testCase.verifyTrue(config.nameMatches(level, "session-m110-20250523-001"));
            testCase.verifyFalse(config.nameMatches(level, "scratch"));
            testCase.verifyFalse(config.nameMatches(level, "session-m110-20250523-0011"));
        end
    end
end
