-module(permitio_api_snapshot_tests).
-moduledoc false.
%% Runs tools/api_snapshot.escript in a folder with small modules.
-include_lib("eunit/include/eunit.hrl").

-define(HIDDEN, """
-module(hidden).
-moduledoc false.
-export([run/0]).
-export_type([kept/0]).
-type kept() :: ok.
-type private() :: ok.
-spec run() -> private().
run() -> ok.
""").

writes_all_that_is_public_test_() ->
    Module =
        ~"""
    -module(a).
    -moduledoc "x".
    -export([b/1, a/2, a/1, hidden/0]).
    -export_type([t/1, secret/1, box/0]).
    -type t(Value) :: #{key := Value, more => [t(Value)]}.
    -opaque secret(Value) :: {hidden:kept(), Value}.
    -type box() :: secret(binary()) | file:filename().
    -type private() :: atom().
    -callback changed(box()) -> ok.
    -spec a(Name :: binary()) -> ok.
    -doc "x".
    a(_) -> ok.
    -doc "x".
    -spec a(T, T) -> {ok, T} when T :: box().
    a(_, B) -> {ok, B}.
    -spec b(t(binary())) -> ok | {error, #{kind := closed, message := binary()}}.
    b(_) -> ok = private(ok).
    -doc false.
    -spec hidden() -> hidden:kept().
    hidden() -> 1.
    -spec private(private()) -> private().
    private(A) -> A.
    """,
    Text =
        ~"""
    %% Written by `escript tools/api_snapshot.escript write`. Do not edit.

    -module(a).
    -type box() :: secret(binary()) | file:filename().
    -opaque secret(Value).
    -type t(Value) :: #{key := Value, more => [t(Value)]}.
    -callback changed(box()) -> ok.
    -spec a(Name :: binary()) -> ok.
    -spec a(T, T) -> {ok, T} when T :: box().
    -spec b(t(binary())) -> ok | {error, #{kind := closed, message := binary()}}.

    -module(b).
    -type t() :: a:box().

    """,
    Other = ~"-module(b).\n-moduledoc \"x\".\n-export_type([t/0]).\n-type t() :: a:box().",
    in_folder([Other, Module], fun(Folder) ->
        ?assertEqual({0, ~""}, run(Folder, "write")),
        ?assertEqual({ok, Text}, file:read_file(filename:join(Folder, "api/permitio.txt"))),
        ?assertEqual({0, ~""}, run(Folder, "check"))
    end).

check_shows_what_changed_test_() ->
    Head = ~"-module(a).\n-moduledoc \"x\".\n-export([a/0, b/0]).\na() -> ok.\nb() -> ok.\n",
    Old = <<Head/binary, "-spec a() -> ok.\n-spec b() -> ok.">>,
    New = <<Head/binary, "-spec a() -> ok | error.\n-spec b() -> ok.">>,
    in_folder([Old], fun(Folder) ->
        ?assertEqual(
            {1, ~"There is no api/permitio.txt. Run `write`.\n"}, run(Folder, "check")
        ),
        {0, ~""} = run(Folder, "write"),
        ok = file:write_file(filename:join(Folder, "src/a0.erl"), New),
        ?assertEqual(
            {1,
                ~"""
            api/permitio.txt is not current. Read this difference, and then run `write`:
            - a: -spec a() -> ok.
            + a: -spec a() -> ok | error.

            """},
            run(Folder, "check")
        )
    end).

refuses_test_() ->
    [
        {Problem,
            in_folder(Modules, fun(Folder) ->
                ?assertEqual({1, <<Problem/binary, "\n">>}, run(Folder, "write")),
                ?assertEqual([], filelib:wildcard(filename:join(Folder, "api/*")))
            end)}
     || {Problem, Modules} <- [
            {~"a:a/0 has no specification", [public(~"a() -> ok.")]},
            {~"a:a/0 names the type hidden:kept/0, which is not public", [
                public(~"-spec a() -> [hidden:kept()].\na() -> ok.")
            ]},
            {~"a:a/0 names the type a:t/0, which is not public", [
                public(~"-type t() :: ok.\n-spec a() -> {ok, #{x := t()}}.\na() -> ok.")
            ]},
            {~"src/a0.erl:4: syntax error before: '->'", [public(~"a( -> ok.")]},
            {~"There is no module in src. Run this in the folder of the repository.", []}
        ]
    ] ++
        [
            {"a wrong command",
                in_folder([], fun(Folder) ->
                    ?assertMatch({1, <<"Usage: ", _/binary>>}, run(Folder, "wrong"))
                end)}
        ].

%% Helpers

public(Code) ->
    <<"-module(a).\n-moduledoc \"x\".\n-export([a/0]).\n", Code/binary>>.

in_folder(Modules, Test) ->
    Files =
        #{
            lists:concat(["src/a", Number, ".erl"]) => Text
         || {Number, Text} <- lists:enumerate(0, Modules)
        },
    {timeout, 60, fun() ->
        permitio_files:with(Files#{"src/generated/hidden.erl" => ?HIDDEN}, Test)
    end}.

run(Folder, Command) ->
    Tool = filename:absname("tools/api_snapshot.escript"),
    Port = open_port({spawn_executable, filename:join(code:root_dir(), "bin/escript")}, [
        {args, [Tool, Command]}, {cd, Folder}, exit_status, stderr_to_stdout, binary
    ]),
    until_the_end(Port, ~"").

until_the_end(Port, Shown) ->
    receive
        {Port, {data, Data}} -> until_the_end(Port, <<Shown/binary, Data/binary>>);
        {Port, {exit_status, Status}} -> {Status, Shown}
    end.
