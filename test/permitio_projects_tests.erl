-module(permitio_projects_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_page_test() ->
    run([{reply, 200, [project(~"my shop")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_projects:list(Client, #{page => 2, per_page => 5}),
        ?assertMatch(
            #{items := [#{key := ~"my shop"}], total_count := null, page_count := null}, Page
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/projects?page=2&per_page=5", none}], permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_projects:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_projects:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/projects?page=1", none},
                {~"GET", ~"/v2/projects?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [project(~"a")]}, {reply, 200, [project(~"b")]}, {reply, 200, []}],
    run(Plan, fun(Client, Stub) ->
        Iterator = permitio_projects:all(Client, #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Projects} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Projects),
        ?assertEqual(
            [
                {~"GET", ~"/v2/projects?page=1&per_page=1", none},
                {~"GET", ~"/v2/projects?page=2&per_page=1", none},
                {~"GET", ~"/v2/projects?page=3&per_page=1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_settings_test() ->
    Reply = (project(~"my shop"))#{settings => #{city => ~"Oslo"}},
    run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{settings := Settings} = Project} = permitio_projects:get(Client, ~"my shop"),
        ?assertEqual(#{~"city" => ~"Oslo"}, Settings()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Project]), "Oslo")),
        ?assertEqual([{~"GET", ~"/v2/projects/my%20shop", none}], permitio_fixture:sent(Stub))
    end).

create_test() ->
    run([{reply, 200, project(~"my shop")}], fun(Client, Stub) ->
        {ok, Project} = permitio_projects:create(Client, #{
            key => ~"my shop",
            name => ~"My shop",
            initial_environments => [#{key => ~"dev", name => ~"Dev"}]
        }),
        ?assertMatch(#{key := ~"my shop", description := null}, Project),
        ?assertEqual(
            [
                {~"POST", ~"/v2/projects", #{
                    ~"key" => ~"my shop",
                    ~"name" => ~"My shop",
                    ~"initial_environments" => [#{~"key" => ~"dev", ~"name" => ~"Dev"}]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    run([{reply, 200, project(~"my shop")}], fun(Client, Stub) ->
        Changes = #{name => ~"My shop", description => null},
        ?assertMatch(
            {ok, #{key := ~"my shop", description := null}},
            permitio_projects:update(Client, ~"my shop", Changes)
        ),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/projects/my%20shop", #{
                    ~"name" => ~"My shop", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_projects:delete(Client, ~"my shop")),
        ?assertEqual([{~"DELETE", ~"/v2/projects/my%20shop", none}], permitio_fixture:sent(Stub))
    end).

%% What is refused, before a request is sent

refuses_test_() ->
    [
        {Message, fun() ->
            run([], fun(Client, Stub) ->
                {error, Error} = Call(Client),
                ?assertMatch(#{kind := invalid_argument}, Error),
                ?assertEqual(list_to_binary(Message), map_get(message, Error)),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Call, Message} <- [
            {
                fun(Client) -> permitio_projects:list(Client, #{search => ~"shop"}) end,
                "list_projects: the options have no search"
            },
            {
                fun(Client) -> permitio_projects:get(Client, "shop") end,
                "get_project: proj_id must be text as a binary, such as ~\"alice\""
            },
            {
                fun(Client) -> permitio_projects:create(Client, #{key => ~"shop"}) end,
                "create_project: project needs the field name"
            },
            {
                fun(Client) ->
                    permitio_projects:create(Client, #{
                        key => ~"shop", name => ~"Shop", initial_environments => [#{key => ~"dev"}]
                    })
                end,
                "create_project: project.initial_environments[0] needs the field name"
            },
            {
                fun(Client) -> permitio_projects:update(Client, ~"shop", #{key => ~"store"}) end,
                "update_project: changes has no field key"
            },
            {
                fun(Client) -> permitio_projects:delete(Client, ~"a/b") end,
                "delete_project: proj_id has a slash or a control character"
            }
        ]
    ].

%% Without a scope, so a call that looked one up would send one more request.
run(Plan, Fun) ->
    permitio_fixture:run(#{scope => unset}, Plan, Fun).

project(Key) ->
    #{
        key => Key,
        id => ~"1",
        organization_id => ~"o",
        name => ~"My shop",
        created_at => ~"2026-01-02T03:04:05Z",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
