-module(permitio_environments_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(ENVS, "/v2/projects/my%20shop/envs").
-define(COPY, #{
    target_environment => #{existing => ~"staging"}, conflict_strategy => ~"overwrite"
}).
-define(COPY_JSON, #{
    ~"target_env" => #{~"existing" => ~"staging"}, ~"conflict_strategy" => ~"overwrite"
}).

%% Environments

list_sends_the_page_test() ->
    Reply = (environment(~"dev"))#{email_configuration => ~"m1"},
    run([{reply, 200, [Reply]}], fun(Client, Stub) ->
        {ok, Page} = permitio_environments:list(Client, ~"my shop", #{page => 2, per_page => 5}),
        ?assertMatch(
            #{
                items := [#{key := ~"dev", email_configuration := ~"m1"}],
                total_count := null,
                page_count := null
            },
            Page
        ),
        ?assertEqual(
            [{~"GET", <<?ENVS, "?page=2&per_page=5">>, none}], permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_environments:list(Client, ~"my shop")),
        Iterator = permitio_environments:all(Client, ~"my shop"),
        ?assertEqual({ok, []}, permitio_pages:to_list(Iterator)),
        ?assertEqual(
            [
                {~"GET", <<?ENVS, "?page=1">>, none},
                {~"GET", <<?ENVS, "?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, [environment(~"a")]}, {reply, 200, [environment(~"b")]}, {reply, 200, []}
    ],
    run(Plan, fun(Client, Stub) ->
        Iterator = permitio_environments:all(Client, ~"my shop", #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Environments} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Environments),
        ?assertEqual(
            [
                {~"GET", <<?ENVS, "?page=1&per_page=1">>, none},
                {~"GET", <<?ENVS, "?page=2&per_page=1">>, none},
                {~"GET", <<?ENVS, "?page=3&per_page=1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_settings_test() ->
    Reply = (environment(~"dev"))#{settings => #{city => ~"Oslo"}},
    run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Environment} = permitio_environments:get(Client, ~"my shop", ~"my dev"),
        #{key := ~"dev", settings := Settings} = Environment,
        ?assertEqual(#{~"city" => ~"Oslo"}, Settings()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Environment]), "Oslo")),
        ?assertEqual([{~"GET", <<?ENVS, "/my%20dev">>, none}], permitio_fixture:sent(Stub))
    end).

create_test() ->
    run([{reply, 200, environment(~"dev")}], fun(Client, Stub) ->
        {ok, Environment} = permitio_environments:create(Client, ~"my shop", #{
            key => ~"dev", name => ~"Dev"
        }),
        ?assertMatch(#{key := ~"dev", email_configuration := null}, Environment),
        ?assertEqual(
            [{~"POST", <<?ENVS>>, #{~"key" => ~"dev", ~"name" => ~"Dev"}}],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    run([{reply, 200, environment(~"dev")}], fun(Client, Stub) ->
        Changes = #{name => ~"Dev", description => null},
        ?assertMatch(
            {ok, #{name := ~"Dev", description := null}},
            permitio_environments:update(Client, ~"my shop", ~"my dev", Changes)
        ),
        ?assertEqual(
            [
                {~"PATCH", <<?ENVS, "/my%20dev">>, #{
                    ~"name" => ~"Dev", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_environments:delete(Client, ~"my shop", ~"my dev")),
        ?assertEqual([{~"DELETE", <<?ENVS, "/my%20dev">>, none}], permitio_fixture:sent(Stub))
    end).

stats_leaves_out_the_key_of_a_pdp_test() ->
    Pdp = #{
        id => ~"c1",
        organization_id => ~"o",
        project_id => ~"p1",
        environment_id => ~"e1",
        client_secret => ~"canary-canary-canary"
    },
    Counts = #{
        mau => 7,
        policies => 1,
        resources => 2,
        roles => 3,
        tenants => 4,
        users => 5,
        has_decision_logs => true
    },
    Reply = (environment(~"dev"))#{pdp_configs => [Pdp], stats => Counts},
    run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Environment} = permitio_environments:stats(Client, ~"my shop", ~"my dev"),
        ?assertMatch(#{key := ~"dev", stats := #{mau := 7, users := 5}}, Environment),
        #{pdp_configs := [#{id := ~"c1"} = Read]} = Environment,
        ?assertNot(is_map_key(client_secret, Read)),
        ?assertEqual([{~"GET", <<?ENVS, "/my%20dev/stats">>, none}], permitio_fixture:sent(Stub))
    end).

%% Copies

copy_test() ->
    run([{reply, 201, environment(~"staging")}], fun(Client, Stub) ->
        ?assertMatch(
            {ok, #{key := ~"staging"}},
            permitio_environments:copy(Client, ~"my shop", ~"my dev", ?COPY)
        ),
        ?assertEqual(
            [{~"POST", <<?ENVS, "/my%20dev/copy">>, ?COPY_JSON}], permitio_fixture:sent(Stub)
        )
    end).

follows_a_copy_to_its_end_test() ->
    Plan = [
        {reply, 202, task(~"processing")},
        {reply, 200, task(~"processing")},
        {reply, 200, (task(~"success"))#{result => environment(~"staging")}}
    ],
    run(Plan, fun(Client, Stub) ->
        {ok, #{task_id := Id} = Started} =
            permitio_environments:start_copy(Client, ~"my shop", ~"my dev", ?COPY),
        ?assertMatch(#{status := ~"processing", result := null, error := null}, Started),
        ?assertMatch(
            {ok, #{status := ~"processing"}},
            permitio_environments:get_copy_result(Client, ~"my shop", ~"my dev", Id)
        ),
        ?assertMatch(
            {ok, #{status := ~"success", result := #{key := ~"staging"}}},
            permitio_environments:get_copy_result(Client, ~"my shop", ~"my dev", Id, #{
                wait => 20_000
            })
        ),
        ?assertEqual(
            [
                {~"POST", <<?ENVS, "/my%20dev/copy/async">>, ?COPY_JSON},
                {~"GET", <<?ENVS, "/my%20dev/copy/async/t%201/result">>, none},
                {~"GET", <<?ENVS, "/my%20dev/copy/async/t%201/result?wait=20">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The call itself succeeded.
a_copy_that_failed_is_no_error_test() ->
    Error = #{
        id => ~"x",
        title => ~"Conflict",
        error_code => ~"DUPLICATE_ENTITY",
        message => ~"The role exists"
    },
    run([{reply, 202, (task(~"failure"))#{error => Error}}], fun(Client, Stub) ->
        {ok, Task} =
            permitio_environments:start_copy(Client, ~"my shop", ~"my dev", ?COPY, #{
                wait => 2_500
            }),
        ?assertMatch(
            #{status := ~"failure", result := null, error := #{message := ~"The role exists"}},
            Task
        ),
        ?assertEqual(
            [{~"POST", <<?ENVS, "/my%20dev/copy/async?wait=2.5">>, ?COPY_JSON}],
            permitio_fixture:sent(Stub)
        )
    end).

%% The reply comes after the time limit of the call alone.
adds_the_wait_to_the_time_limit_test_() ->
    Slow = [{stall, 600}, {reply, 200, task(~"success")}],
    Wait = #{wait => 5_000},
    [
        {Title,
            {timeout, 10, fun() ->
                run([Slow], fun(Client, _) ->
                    Impatient = permitio:with_timeout(Client, 300),
                    ?assertMatch({ok, #{status := ~"success"}}, Call(Impatient))
                end)
            end}}
     || {Title, Call} <- [
            {"start_copy", fun(Client) ->
                permitio_environments:start_copy(Client, ~"my shop", ~"my dev", ?COPY, Wait)
            end},
            {"get_copy_result", fun(Client) ->
                permitio_environments:get_copy_result(Client, ~"my shop", ~"my dev", ~"t", Wait)
            end}
        ]
    ].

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
                fun(Client) -> permitio_environments:list(Client, ~"shop", #{key => ~"dev"}) end,
                "list_environments: the options have no key"
            },
            {
                fun(Client) ->
                    permitio_pages:next(permitio_environments:all(Client, undefined))
                end,
                "list_environments: proj_id must be text as a binary, such as ~\"alice\""
            },
            {
                fun(Client) -> permitio_environments:get(Client, ~"shop", ~"a/b") end,
                "get_environment: env_id has a slash or a control character"
            },
            {
                fun(Client) -> permitio_environments:create(Client, ~"shop", #{key => ~"dev"}) end,
                "create_environment: environment needs the field name"
            },
            {
                fun(Client) ->
                    permitio_environments:update(Client, ~"shop", ~"dev", #{name => null})
                end,
                "update_environment: changes.name cannot be null here. Leave the field out"
            },
            {
                fun(Client) -> permitio_environments:delete(Client, ~"shop", ~"") end,
                "delete_environment: env_id is blank"
            },
            {
                fun(Client) -> permitio_environments:stats(Client, ~"..", ~"dev") end,
                "stats_environments: proj_id has a part that is . or .."
            },
            {
                fun(Client) ->
                    permitio_environments:copy(Client, ~"shop", ~"dev", #{
                        target_environment => ~"staging"
                    })
                end,
                "copy_environment: copy.target_environment must be a map"
            },
            {
                fun(Client) ->
                    permitio_environments:start_copy(Client, ~"shop", ~"dev", #{scope => #{}})
                end,
                "copy_environment_async: copy needs the field target_environment"
            },
            {
                fun(Client) ->
                    permitio_environments:start_copy(Client, ~"shop", ~"dev", ?COPY, #{
                        wait => 60_001
                    })
                end,
                "copy_environment_async: wait must be a number of milliseconds from 0 to 60000"
            },
            {
                fun(Client) ->
                    permitio_environments:get_copy_result(Client, ~"shop", ~"dev", null)
                end,
                "get_copy_environment_async_result: task_id must be text as a binary, such as "
                "~\"alice\""
            },
            {
                fun(Client) ->
                    permitio_environments:get_copy_result(Client, ~"shop", ~"dev", ~"t", #{
                        wait => 0.5
                    })
                end,
                "get_copy_environment_async_result: wait must be a number of milliseconds from 0 "
                "to 60000"
            }
        ]
    ].

%% Without a scope, so a call that looked one up would send one more request.
run(Plan, Fun) ->
    permitio_fixture:run(#{scope => unset}, Plan, Fun).

%% Replies

environment(Key) ->
    #{
        key => Key,
        id => ~"e1",
        organization_id => ~"o",
        project_id => ~"p1",
        name => ~"Dev",
        created_at => ~"2026-01-02T03:04:05Z",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.

task(Status) ->
    #{task_id => ~"t 1", status => Status}.
