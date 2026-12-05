function checkMatlabCode()
%checkMatlabCode Fail when Code Analyzer reports a message in src/matlab
%
%   checkMatlabCode() runs checkcode on every .m file under src/matlab,
%   prints each message with its file and line, and raises an error when
%   there is at least one message.

    thisDir = fileparts(mfilename("fullpath"));
    files = dir(fullfile(thisDir, "**", "*.m"));
    messageCount = 0;
    for i = 1:numel(files)
        filePath = fullfile(files(i).folder, files(i).name);
        messages = checkcode(filePath, "-id");
        for j = 1:numel(messages)
            fprintf("%s:%d %s %s\n", filePath, messages(j).line, messages(j).id, messages(j).message);
        end
        messageCount = messageCount + numel(messages);
    end
    if messageCount > 0
        error("dsm:tests:CodeAnalyzerMessages", ...
            "Code Analyzer reported %d message(s) in src/matlab. " + ...
            "Fix each one, or suppress it on its line with a comment that states why.", messageCount)
    end
end
