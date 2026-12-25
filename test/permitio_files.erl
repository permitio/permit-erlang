-module(permitio_files).
-moduledoc false.
%% Files that exist only during a test.

-export([with/2]).

%% Calls the function with a new folder that has these files, and deletes the folder afterwards.
-spec with(#{Path :: file:name_all() => iodata()}, fun((Folder :: file:filename()) -> T)) -> T.
with(Files, Fun) ->
    Unique = [os:getpid(), "-", integer_to_list(erlang:unique_integer([positive]))],
    Folder = filename:join(os:getenv("TMPDIR", "/tmp"), lists:append(["permitio-test-" | Unique])),
    ok = file:make_dir(Folder),
    try
        maps:foreach(
            fun(Path, Content) ->
                File = filename:join(Folder, Path),
                ok = filelib:ensure_dir(File),
                ok = file:write_file(File, Content)
            end,
            Files
        ),
        Fun(Folder)
    after
        ok = file:del_dir_r(Folder)
    end.
