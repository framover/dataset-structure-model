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
                    {"yyMMdd", "690518", "date", "1969-05-18"}, ...  % two-digit years: 1969-2068, as strptime
                    {"yyMMdd", "680518", "date", "2068-05-18"}}
        % {pattern, text, value}; "" is no value
        regexCase = {{"^sub-(\d+)", "sub-01", "01"}, ...         % first capture group
                     {"^sub-\d+", "sub-01_c3", "sub-01"}, ...    % no group: the whole match
                     {"^a(\d+)$|^b\d+$", "b2", ""}, ...          % the only group takes no part in the match
                     {"(x)?(\d+)", "12", ""}, ...                % the first group is absent, a later one is not
                     {"^a(\d*)$", "a", ""}, ...                  % the group captures nothing
                     {"^(?!sub-)", "notes", ""}, ...             % a zero-length whole match
                     {"^(?:ses|run)-(\d+)", "run-7", "7"}, ...   % (?: is not a capture group
                     {"^[(](\d+)[)]", "(12)", "12"}, ...         % a parenthesis in a bracket class is not a group
                     {"^\((\d+)\)", "(12)", "12"}, ...          % nor is an escaped one
                     {"^zzz", "abc", ""}}                        % no match
        % {pattern, where its first capture group sits}
        groupCase = {{"^sub-\d+", "none"}, ...
                     {"^sub-(\d+)", "top"}, ...
                     {"^(?:sub|m)-(\d+)", "top"}, ...            % after a non-capturing group, not inside it
                     {"(?i)^(?!x)(\d+)", "top"}, ...             % after an inline flag and a lookahead
                     {"^sub-\d+(?:_c(\d+))?", "nested"}, ...     % inside a non-capturing group
                     {"^(?=.*_c(\d+))", "nested"}, ...           % inside a lookahead
                     {"^(sub-(\d+))", "top"}, ...                % the first group is the outer one
                     {"^\(x\)[(](\d+)", "top"}, ...             % escaped and bracketed parentheses open no group
                     {"^[]()]+\d", "none"}, ...                  % a "]" right after "[" is a literal
                     {"^[^]()]+\d", "none"}}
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

        function unparsableTemporalIsNone(testCase)
            value = dsm.internal.coerceValue("not-a-date", struct("dataType", "date"), struct("valueFormat", "yyyyMMdd"));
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

        function zeroLengthMatchIsAMatch(testCase)
            testCase.verifyTrue(dsm.internal.matchesPattern("notes", "^(?!sub-)"));
            testCase.verifyFalse(dsm.internal.matchesPattern("sub-01", "^(?!sub-)"));
            testCase.verifyTrue(dsm.internal.matchesPattern("", "^$"));
            testCase.verifyTrue(dsm.internal.matchesPattern("m110", "\d{3}$"));
            testCase.verifyFalse(dsm.internal.matchesPattern("m110", "^\d"));
            definition = struct("dataType", "string", "validation", struct("pattern", "^(?!00)"));
            testCase.verifyEqual(dsm.internal.validateValue("01", definition), "");
            testCase.verifyNotEqual(dsm.internal.validateValue("007", definition), "");
        end

        function regexValueIsFirstGroupOrWholeMatch(testCase, regexCase)
            testCase.verifyEqual(dsm.internal.regexValue(regexCase{2}, regexCase{1}), string(regexCase{3}));
        end

        function dynamicExpressionNeverReachesRegexp(testCase)
            inert = "(?@pause(0))";  % the command does nothing
            testCase.verifyTrue(dsm.internal.hasDynamicExpression(inert));
            testCase.verifyTrue(dsm.internal.hasDynamicExpression("^a(??\d)"));
            testCase.verifyTrue(dsm.internal.hasDynamicExpression("\\(?@x)"));       % an escaped backslash, then a real parenthesis
            testCase.verifyFalse(dsm.internal.hasDynamicExpression("^\(??x"));        % an escaped parenthesis made lazily optional
            testCase.verifyFalse(dsm.internal.hasDynamicExpression("^(?:a|b)(?=c)(?!d)(?i)x??"));
            testCase.verifyError(@() dsm.internal.matchesPattern("abc", inert), "dsm:pattern:DynamicExpression");
            testCase.verifyError(@() dsm.internal.regexValue("abc", "^(a)" + inert), "dsm:pattern:DynamicExpression");
        end

        function firstCaptureGroupIsClassified(testCase, groupCase)
            testCase.verifyEqual(dsm.internal.firstCaptureGroup(groupCase{1}), string(groupCase{2}));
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
