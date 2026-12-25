-module(permitio_access_requests_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(ANN, #{config => ~"config|1", user => ~"ann|1", tenant => ~"acme|1"}).

%% Access requests

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [request(~"pending")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_access_requests:list(Client, ?ANN, #{
            resource => ~"document",
            resource_instance_id => ~"doc 1",
            role => ~"editor",
            status => ~"pending",
            page => 2,
            per_page => 5
        }),
        ?assertMatch(
            #{
                items := [#{status := ~"pending", details := #{role := ~"editor"}}],
                total_count := 7
            },
            Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/access_requests/config%7C1/user/ann%7C1/tenant/acme%7C1",
                        "?resource=document&resource_instance_id=doc%201&role=editor",
                        "&status=pending&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Empty = {reply, 200, #{data => []}},
    permitio_fixture:run([Empty, Empty], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_access_requests:list(Client, ?ANN)),
        All = permitio_access_requests:all(Client, ?ANN),
        ?assertEqual({ok, []}, permitio_pages:to_list(All)),
        Path = ~"/v2/facts/p/e/access_requests/config%7C1/user/ann%7C1/tenant/acme%7C1",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=1">>, none},
                {~"GET", <<Path/binary, "?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, #{data => [request(~"pending")]}},
        {reply, 200, #{data => [request(~"denied")]}},
        {reply, 200, #{data => []}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_access_requests:all(Client, ?ANN, #{role => ~"editor"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Requests} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{status := ~"pending"}, #{status := ~"denied"}], Requests),
        Path = ~"/v2/facts/p/e/access_requests/config%7C1/user/ann%7C1/tenant/acme%7C1?role=editor",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

create_and_get_test() ->
    Reply = {reply, 200, request(~"pending")},
    permitio_fixture:run([Reply, Reply], fun(Client, Stub) ->
        {ok, Created} = permitio_access_requests:create(Client, ?ANN, #{
            details => #{role => ~"editor", tenant => ~"acme"}, reason => ~"I write the minutes"
        }),
        ?assertMatch(#{id := ~"1", details := #{role := ~"editor"}}, Created),
        ?assertEqual(
            {ok, Created}, permitio_access_requests:get(Client, ?ANN, ~"request|1")
        ),
        Path = ~"/v2/facts/p/e/access_requests/config%7C1/user/ann%7C1/tenant/acme%7C1",
        ?assertEqual(
            [
                {~"POST", Path, #{
                    ~"access_request_details" => #{~"role" => ~"editor", ~"tenant" => ~"acme"},
                    ~"reason" => ~"I write the minutes"
                }},
                {~"GET", <<Path/binary, "/request%7C1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

approve_deny_and_cancel_test() ->
    Plan = [{reply, 200, request(Status)} || Status <- [~"approved", ~"denied", ~"canceled"]],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Review = #{reviewer_comment => ~"For one month"},
        ?assertMatch(
            {ok, #{status := ~"approved"}},
            permitio_access_requests:approve(Client, ?ANN, ~"request|1", Review)
        ),
        ?assertMatch(
            {ok, #{status := ~"denied"}},
            permitio_access_requests:deny(Client, ?ANN, ~"request|1", Review)
        ),
        ?assertMatch(
            {ok, #{status := ~"canceled"}},
            permitio_access_requests:cancel(Client, ?ANN, ~"request|1")
        ),
        Path =
            <<"/v2/facts/p/e/access_requests/config%7C1/user/ann%7C1/tenant/acme%7C1",
                "/request%7C1">>,
        Sent = #{~"reviewer_comment" => ~"For one month"},
        ?assertEqual(
            [
                {~"PUT", <<Path/binary, "/approve">>, Sent},
                {~"PUT", <<Path/binary, "/deny">>, Sent},
                {~"PUT", <<Path/binary, "/cancel">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_reviewer_can_change_the_role_test() ->
    permitio_fixture:run([{reply, 200, request(~"pending")}], fun(Client, Stub) ->
        {ok, _} = permitio_access_requests:update_reviewer(Client, ?ANN, ~"request|1", #{
            reviewer_comment => ~"To read is enough", role => ~"viewer"
        }),
        ?assertEqual(
            [
                {
                    ~"PATCH",
                    <<"/v2/facts/p/e/access_requests/config%7C1/user/ann%7C1/tenant/acme%7C1",
                        "/request%7C1/reviewer">>,
                    #{~"reviewer_comment" => ~"To read is enough", ~"role" => ~"viewer"}
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What is sent again

%% After a server error the first request may have decided, and the API refuses the second one.
decides_only_once_test_() ->
    Options = #{max_retries => 1, max_backoff => 0},
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [{reply, 503, #{}}], fun(Client, _) ->
                ?assertMatch({error, #{status := 503}}, Call(Client))
            end),
            Plan = [{reply, 429, #{}}, {reply, 200, request(~"approved")}],
            permitio_fixture:run(Options, Plan, fun(Client, _) ->
                ?assertMatch({ok, _}, Call(Client))
            end)
        end}
     || {Title, Call} <- [
            {"approve", fun(Client) ->
                permitio_access_requests:approve(Client, ?ANN, ~"1", #{})
            end},
            {"deny", fun(Client) -> permitio_access_requests:deny(Client, ?ANN, ~"1", #{}) end},
            {"cancel", fun(Client) -> permitio_access_requests:cancel(Client, ?ANN, ~"1") end}
        ]
    ].

%% What is refused, before a request is sent

refuses_test_() ->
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
                fun(Client) -> permitio_access_requests:list(Client, ?ANN, #{rol => ~"editor"}) end,
                "list_access_requests: the options have no rol"
            },
            {
                fun(Client) -> permitio_access_requests:list(Client, ?ANN, #{role => ~""}) end,
                "list_access_requests: role is blank. Give a value, or leave it out"
            },
            {
                fun(Client) ->
                    permitio_access_requests:create(Client, ?ANN, #{details => #{role => ~"a"}})
                end,
                "create_access_request: request.details needs the field tenant"
            },
            {
                fun(Client) ->
                    permitio_access_requests:approve(Client, ?ANN, ~"1", #{role => ~"viewer"})
                end,
                "approve_access_request: review.role is ignored by the API here. Set it with "
                "permitio_elements:update_access_request_reviewer/5 first"
            },
            {
                fun(Client) ->
                    permitio_access_requests:deny(Client, ?ANN, ~"1", #{role => ~"viewer"})
                end,
                "deny_access_request: review has no field role"
            },
            {
                fun(Client) -> permitio_access_requests:get(Client, ?ANN, "1") end,
                "get_access_request: access_request_id must be text as a binary, such as ~\"alice\""
            }
        ]
    ].

%% Each function checks for whom it is called.
refuses_a_wrong_actor_test_() ->
    [
        {Name ++ Message, fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                {error, Error} = Call(Client, Actor),
                ?assertEqual(list_to_binary(Name ++ Message), map_get(message, Error)),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Name, Call} <- [
            {"list_access_requests", fun permitio_access_requests:list/2},
            {"list_access_requests", fun(Client, Actor) ->
                permitio_pages:next(permitio_access_requests:all(Client, Actor))
            end},
            {"get_access_request", fun(Client, Actor) ->
                permitio_access_requests:get(Client, Actor, ~"1")
            end},
            {"create_access_request", fun(Client, Actor) ->
                Request = #{details => #{role => ~"editor", tenant => ~"acme"}},
                permitio_access_requests:create(Client, Actor, Request)
            end},
            {"approve_access_request", fun(Client, Actor) ->
                permitio_access_requests:approve(Client, Actor, ~"1", #{})
            end},
            {"deny_access_request", fun(Client, Actor) ->
                permitio_access_requests:deny(Client, Actor, ~"1", #{})
            end},
            {"cancel_access_request", fun(Client, Actor) ->
                permitio_access_requests:cancel(Client, Actor, ~"1")
            end},
            {"update_access_request_reviewer", fun(Client, Actor) ->
                permitio_access_requests:update_reviewer(Client, Actor, ~"1", #{})
            end}
        ],
        {Actor, Message} <- [
            {maps:remove(user, ?ANN), ": user_id is blank"},
            {maps:put(user_id, ~"bob", ?ANN), ": the second argument has no field user_id"},
            {~"ann|1", ": the second argument must be a map"}
        ]
    ].

%% Replies

request(Status) ->
    #{
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        requesting_user_id => ~"2",
        status => Status,
        access_request_details => #{resource => ~"document", role => ~"editor", tenant => ~"acme"},
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
