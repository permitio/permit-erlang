-module(permitio_audit_logs_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filters_and_the_page_test() ->
    Reply = #{data => [audit_log(~"l1")], total_count => 20000, page_count => 4000},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Page} = permitio_audit_logs:list(Client, #{
            action => ~"read",
            decision => false,
            pdp_id => ~"c1",
            query => ~"get_user_permissions",
            resources => ~"document",
            tenant => ~"t&1",
            timestamp_from => ~"2026-01-01T02:00:00+02:00",
            timestamp_to => 1767225660,
            users => [~"a b", ~"bob@example.com"],
            page => 2,
            per_page => 5
        }),
        ?assertMatch(
            #{items := [#{id := ~"l1", decision := false}], total_count := 20000}, Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/pdps/p/e/audit_logs?action=read&decision=false&pdp_id=c1",
                        "&query=get_user_permissions&resources=document&tenant=t%261",
                        "&timestamp_from=1767225600&timestamp_to=1767225660",
                        "&users=a%20b&users=bob%40example.com&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([audit_logs([]), audit_logs([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_audit_logs:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_audit_logs:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/pdps/p/e/audit_logs?page=1", none},
                {~"GET", ~"/v2/pdps/p/e/audit_logs?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The API answers a page after its first 10,000 audit logs with an error.
all_gives_the_pages_before_the_limit_of_the_api_test() ->
    Plan = [
        audit_logs([audit_log(~"l1")]),
        audit_logs([audit_log(~"l2")]),
        {reply, 400, #{error_code => ~"MAX_RESULTS"}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        First = permitio_audit_logs:all(Client, #{decision => true}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, [#{id := ~"l1"}], Second} = permitio_pages:next(First),
        {ok, [#{id := ~"l2"}], Third} = permitio_pages:next(Second),
        ?assertMatch(
            {error, #{kind := api, status := 400, code := ~"MAX_RESULTS"}},
            permitio_pages:next(Third)
        ),
        ?assertEqual(
            [
                {~"GET", ~"/v2/pdps/p/e/audit_logs?decision=true&page=1&per_page=100", none},
                {~"GET", ~"/v2/pdps/p/e/audit_logs?decision=true&page=2&per_page=100", none},
                {~"GET", ~"/v2/pdps/p/e/audit_logs?decision=true&page=3&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_what_the_application_sent_test() ->
    Reply = (audit_log(~"l1"))#{
        user_key => ~"ann",
        user_email => ~"ann@example.com",
        context => #{city => ~"Oslo"},
        raw_data => #{decision_id => ~"d1", input => #{city => ~"Oslo"}}
    },
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, AuditLog} = permitio_audit_logs:get(Client, ~"a b"),
        #{user_key := ~"ann", user_email := Email, raw_data := RawData} = AuditLog,
        ?assertEqual(~"ann@example.com", Email()),
        ?assertMatch(#{~"decision_id" := ~"d1"}, RawData()),
        Printed = io_lib:format("~tp", [AuditLog]),
        ?assertEqual(nomatch, re:run(Printed, "ann@example|Oslo|d1")),
        ?assertEqual(
            [{~"GET", ~"/v2/pdps/p/e/audit_logs/a%20b", none}], permitio_fixture:sent(Stub)
        )
    end).

%% The API filters by time only if a request has both ends.
a_range_can_have_one_end_or_one_moment_test() ->
    Reply = audit_logs([]),
    permitio_fixture:run(lists:duplicate(5, Reply), fun(Client, Stub) ->
        Time = ~"2026-01-01T00:00:00Z",
        {ok, _} = permitio_audit_logs:list(Client, #{timestamp_from => Time}),
        {ok, _} = permitio_audit_logs:list(Client, #{timestamp_to => Time}),
        {ok, _} = permitio_audit_logs:list(Client, #{
            timestamp_from => Time, timestamp_to => 1767225600
        }),
        {ok, _} = permitio_audit_logs:list(Client, #{timestamp_to => 0}),
        {ok, []} = permitio_pages:to_list(
            permitio_audit_logs:all(Client, #{timestamp_from => Time})
        ),
        ?assertEqual(
            [
                ~"timestamp_from=1767225600&timestamp_to=253402300799&page=1",
                ~"timestamp_from=1&timestamp_to=1767225600&page=1",
                ~"timestamp_from=1767225600&timestamp_to=1767225600&page=1",
                ~"timestamp_from=1&timestamp_to=1&page=1",
                ~"timestamp_from=1767225600&timestamp_to=253402300799&page=1&per_page=100"
            ],
            [
                Query
             || {~"GET", <<"/v2/pdps/p/e/audit_logs?", Query/binary>>, none} <-
                    permitio_fixture:sent(Stub)
            ]
        )
    end).

a_range_can_end_with_the_year_9999_in_every_zone_test() ->
    permitio_fixture:run([audit_logs([]), audit_logs([])], fun(Client, Stub) ->
        End = ~"9999-12-31T23:59:59-05:00",
        {ok, _} = permitio_audit_logs:list(Client, #{timestamp_to => End}),
        Range = #{timestamp_from => ~"2026-01-01T00:00:00Z", timestamp_to => End},
        ?assertEqual(done, permitio_pages:next(permitio_audit_logs:all(Client, Range))),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/pdps/p/e/audit_logs?timestamp_from=1",
                        "&timestamp_to=253402318799&page=1">>,
                    none
                },
                {
                    ~"GET",
                    <<"/v2/pdps/p/e/audit_logs?timestamp_from=1767225600",
                        "&timestamp_to=253402318799&page=1&per_page=100">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    Start = ~"2026-01-01T00:00:00Z",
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
            {list(#{user => ~"alice"}), "list_audit_logs: the options have no user"},
            {
                list(#{~"users" => ~"alice"}),
                "list_audit_logs: the options need the atom users as a key, not a text"
            },
            {list(#{users => [~"alice", null]}), "list_audit_logs: users " ++ Text},
            {list(#{users => undefined}), "list_audit_logs: users is not set. Leave it out"},
            {
                list(#{users => ~""}),
                "list_audit_logs: users is blank. Give a value, or leave it out"
            },
            {
                list(#{users => [~"alice", ~" "]}),
                "list_audit_logs: users is blank. Give a value, or leave it out"
            },
            {
                list(#{resources => []}),
                "list_audit_logs: resources is empty. Leave it out, or name at least one"
            },
            {list(#{decision => ~"false"}), "list_audit_logs: decision must be true or false"},
            {
                list(#{timestamp_from => ~"2026-01-01"}),
                "list_audit_logs: timestamp_from must be a time such as 2026-01-02T03:04:05Z, "
                "or seconds"
            },
            {
                list(#{timestamp_from => Start, timestamp_to => ~"2025-12-31T23:59:59.999Z"}),
                "list_audit_logs: timestamp_to is before timestamp_from"
            },
            {
                list(#{timestamp_from => Start, timestamp_to => 1767225599}),
                "list_audit_logs: timestamp_to is before timestamp_from"
            },
            {
                list(#{timestamp_from => Start, timestamp_to => undefined}),
                "list_audit_logs: timestamp_to is not set. Leave it out"
            },
            {
                list(#{timestamp_from => null, timestamp_to => Start}),
                "list_audit_logs: timestamp_from is not set. Leave it out"
            },
            {
                list(#{timestamp_to => null}),
                "list_audit_logs: timestamp_to is not set. Leave it out"
            },
            {list(~"alice"), "list_audit_logs: the options must be a map"},
            {
                fun(Client) ->
                    Options = #{timestamp_from => 2, timestamp_to => 1},
                    permitio_pages:next(permitio_audit_logs:all(Client, Options))
                end,
                "list_audit_logs: timestamp_to is before timestamp_from"
            },
            {
                fun(Client) -> permitio_audit_logs:get(Client, ~"") end,
                "get_detailed_audit_log: log_id is blank"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_audit_logs:list(Client, Options) end.

%% Replies

audit_logs(AuditLogs) ->
    {reply, 200, #{data => AuditLogs}}.

audit_log(Id) ->
    #{
        id => Id,
        org_id => ~"o",
        project_id => ~"p",
        env_id => ~"e",
        timestamp => ~"2026-01-02T03:04:05Z",
        decision => false,
        raw_data => #{}
    }.
