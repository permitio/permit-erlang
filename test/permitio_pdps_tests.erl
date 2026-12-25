-module(permitio_pdps_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

%% Configurations

list_leaves_out_what_is_no_part_of_a_configuration_test() ->
    Reply = (config(~"c1"))#{num_shards => 3, client_secret => ~"canary-canary"},
    permitio_fixture:run([{reply, 200, [Reply]}], fun(Client, Stub) ->
        {ok, Page} = permitio_pdps:list(Client, #{page => 2, per_page => 5}),
        ?assertMatch(
            #{items := [#{id := ~"c1", name := null, num_shards := 3}], total_count := null}, Page
        ),
        Printed = io_lib:format("~tp", [permitio:reveal(Page)]),
        ?assertEqual(nomatch, re:run(Printed, "canary")),
        ?assertEqual(
            [{~"GET", ~"/v2/pdps/p/e/configs?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_pdps:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_pdps:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/pdps/p/e/configs?page=1", none},
                {~"GET", ~"/v2/pdps/p/e/configs?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [config(~"c1")]}, {reply, 200, [config(~"c2")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_pdps:all(Client, #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Configs} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{id := ~"c1"}, #{id := ~"c2"}], Configs),
        ?assertEqual(
            [
                {~"GET", ~"/v2/pdps/p/e/configs?page=1&per_page=1", none},
                {~"GET", ~"/v2/pdps/p/e/configs?page=2&per_page=1", none},
                {~"GET", ~"/v2/pdps/p/e/configs?page=3&per_page=1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Refreshes

refresh_test() ->
    permitio_fixture:run([refreshed()], fun(Client, Stub) ->
        ?assertEqual(
            {ok, #{update_id => ~"u1", pdp_ids => [~"c1"]}},
            permitio_pdps:refresh(Client, #{reason => ~"import"})
        ),
        ?assertEqual(
            [{~"POST", ~"/v2/pdps/p/e/configs/refresh", #{~"reason" => ~"import"}}],
            permitio_fixture:sent(Stub)
        )
    end).

refresh_pdp_test() ->
    permitio_fixture:run([refreshed(), refreshed()], fun(Client, Stub) ->
        ?assertEqual(
            {ok, #{update_id => ~"u1", pdp_ids => [~"c1"]}},
            permitio_pdps:refresh_pdp(Client, ~"a b", #{shard_id => 0})
        ),
        {ok, _} = permitio_pdps:refresh_pdp(Client, ~"c1", #{}),
        ?assertEqual(
            [
                {~"POST", ~"/v2/pdps/p/e/configs/a%20b/refresh", #{~"shard_id" => 0}},
                {~"POST", ~"/v2/pdps/p/e/configs/c1/refresh", #{}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% A second refresh only makes the PDPs read the same data again.
sends_a_refresh_again_after_a_failure_test_() ->
    Options = #{max_retries => 1, max_backoff => 0},
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [Failure, refreshed()], fun(Client, Stub) ->
                ?assertMatch({ok, #{update_id := ~"u1"}}, Call(Client)),
                ?assertMatch([Request, Request], permitio_fixture:sent(Stub))
            end)
        end}
     || {Title, Call, Failure} <- [
            {"of all PDPs, after an error", fun(Client) -> permitio_pdps:refresh(Client, #{}) end,
                {reply, 503, #{}}},
            {"of one PDP, after a lost connection",
                fun(Client) -> permitio_pdps:refresh_pdp(Client, ~"c1", #{}) end, drop}
        ]
    ].

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    [
        {Message, fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                {error, Error} = Call(Client),
                ?assertMatch(#{kind := invalid_argument}, Error),
                ?assertEqual(list_to_binary(Message), map_get(message, Error)),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Call, Message} <- [
            {
                fun(Client) -> permitio_pdps:list(Client, #{name => ~"main"}) end,
                "list_pdp_configs: the options have no name"
            },
            {
                fun(Client) ->
                    permitio_pages:next(permitio_pdps:all(Client, #{per_page => 0}))
                end,
                "list_pdp_configs: per_page must be an integer from 1"
            },
            {
                fun(Client) -> permitio_pdps:refresh(Client, #{shard => 1}) end,
                "refresh_environment_pdp_data: request has no field shard"
            },
            {
                fun(Client) -> permitio_pdps:refresh(Client, ~"import") end,
                "refresh_environment_pdp_data: request must be a map"
            },
            {
                fun(Client) -> permitio_pdps:refresh_pdp(Client, undefined, #{}) end,
                "refresh_pdp_data: pdp_id " ++ Text
            },
            {
                fun(Client) -> permitio_pdps:refresh_pdp(Client, ~"c1", #{shard_id => ~"1"}) end,
                "refresh_pdp_data: request.shard_id must be an integer"
            }
        ]
    ].

%% Replies

config(Id) ->
    #{id => Id, organization_id => ~"o", project_id => ~"p", environment_id => ~"e"}.

refreshed() ->
    {reply, 200, #{update_id => ~"u1", pdp_ids => [~"c1"]}}.
