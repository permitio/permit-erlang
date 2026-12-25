-module(permitio_dev_packages_tests).
-moduledoc false.
%% Runs tools/dev_packages.escript in a folder with a small project.
-include_lib("eunit/include/eunit.hrl").

lists_locked_packages_and_all_plugins_test_() ->
    in_folder(files(), fun(Folder) ->
        {0, Text} = run(Folder, ["plugins"]),
        Component = fun(Name, Version) ->
            #{
                ~"type" => ~"library",
                ~"name" => Name,
                ~"version" => Version,
                ~"purl" => <<"pkg:hex/", Name/binary, "@", Version/binary>>
            }
        end,
        ?assertEqual(
            #{
                ~"bomFormat" => ~"CycloneDX",
                ~"specVersion" => ~"1.6",
                ~"version" => 1,
                ~"components" => [
                    Component(~"client", ~"1.2.3"),
                    Component(~"fmt", ~"1.9.0"),
                    Component(~"needed", ~"2.0.0-rc.1")
                ]
            },
            json:decode(Text)
        )
    end).

works_without_a_locked_package_test_() ->
    in_folder((files())#{"rebar.lock" := ~"[].\n"}, fun(Folder) ->
        {0, Text} = run(Folder, ["plugins"]),
        #{~"components" := Components} = json:decode(Text),
        ?assertEqual([~"fmt", ~"needed"], [Name || #{~"name" := Name} <- Components])
    end).

refuses_what_it_cannot_list_test_() ->
    [
        {Problem,
            in_folder(maps:merge(files(), Changed), fun(Folder) ->
                {1, Text} = run(Folder, ["plugins"]),
                ?assertEqual(<<Problem/binary, "\n">>, Text)
            end)}
     || {Problem, Changed} <- [
            {~"plugins has no fmt 1.9.1. Run `rebar3 plugins list` first.", #{
                "rebar.config" => ~"{project_plugins, [{fmt, \"1.9.1\"}]}."
            }},
            {~"rebar.config does not pin the plugin fmt to a version of Hex.", #{
                "rebar.config" => ~"{project_plugins, [fmt]}."
            }},
            {~"rebar.config does not pin the plugin fmt to a version of Hex.", #{
                "rebar.config" => ~"{plugins, [{fmt, {git, \"https://example.com/fmt\"}}]}."
            }},
            {~"rebar.lock has app, which is not from Hex.", #{
                "rebar.lock" => ~"{\"1.2.0\", [{~\"app\", {git, \"https://example.com/app\"}, 0}]}."
            }}
        ]
    ].

needs_the_folder_of_the_plugins_test_() ->
    in_folder(#{}, fun(Folder) ->
        ?assertEqual(
            {1, ~"Usage: escript tools/dev_packages.escript <folder of the plugins>\n"},
            run(Folder, [])
        )
    end).

%% Helpers

files() ->
    #{
        "rebar.config" => ~"{deps, [client]}.\n{project_plugins, [{fmt, \"1.9.0\"}]}.",
        "rebar.lock" =>
            ~"""
        {"1.2.0", [{<<"app">>, {pkg, <<"client">>, <<"1.2.3">>}, 0}]}.
        [{pkg_hash, [{<<"app">>, <<"00">>}]}, {pkg_hash_ext, [{<<"app">>, <<"00">>}]}].
        """,
        "plugins/fmt/hex_metadata.config" => metadata(~"fmt", ~"1.9.0"),
        "plugins/other/hex_metadata.config" => metadata(~"needed", ~"2.0.0-rc.1")
    }.

metadata(Name, Version) ->
    io_lib:format("{<<\"name\">>, ~p}.~n{<<\"version\">>, ~p}.~n", [Name, Version]).

in_folder(Files, Test) ->
    {timeout, 60, fun() -> permitio_files:with(Files, Test) end}.

run(Folder, Arguments) ->
    Tool = filename:absname("tools/dev_packages.escript"),
    Port = open_port({spawn_executable, filename:join(code:root_dir(), "bin/escript")}, [
        {args, [Tool | Arguments]}, {cd, Folder}, exit_status, stderr_to_stdout, binary
    ]),
    until_the_end(Port, ~"").

until_the_end(Port, Shown) ->
    receive
        {Port, {data, Data}} -> until_the_end(Port, <<Shown/binary, Data/binary>>);
        {Port, {exit_status, Status}} -> {Status, Shown}
    end.
