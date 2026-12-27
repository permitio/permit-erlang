-module(permitio_client_tests).

-include_lib("eunit/include/eunit.hrl").

%% The callbacks of a supervisor and of a handler of `logger`.
-export([init/1, log/2]).

-define(KEY, ~"permit_key_FAKEFAKEFAKE").
-define(CONTEXT, #{email => ~"ann-FAKEFAKE@example.com"}).
-define(SCOPE_PATH, ~"/v2/api-key/scope").
-define(SCOPE, #{organization_id => ~"o", project_id => ~"p", environment_id => ~"e"}).
-define(NOT_RUNNING, ~"get_user: the client is not running").

%% Start

starts_without_a_server_test() ->
    {ok, Client} = permitio:start_link(#{
        api_key => ?KEY, api_url => ~"http://127.0.0.1:1", max_retries => 0
    }),
    ?assertMatch({error, #{kind := connection}}, get_user(Client)),
    ok = permitio:stop(Client).

registers_its_name_test() ->
    permitio_fixture:run(#{name => my_permit}, [reply(), reply()], fun(Client, _) ->
        ?assertEqual(Client, whereis(my_permit)),
        ?assertMatch({ok, _}, get_user(my_permit)),
        ?assertMatch({ok, _}, get_user(permitio:with_timeout(my_permit, 1000))),
        ?assertEqual(
            {error, {already_started, Client}},
            permitio:start_link(#{name => my_permit, api_key => ?KEY, api_url => "http://a"})
        )
    end).

returns_an_error_for_wrong_options_test_() ->
    [
        ?_assertEqual(
            {error, #{
                kind => invalid_config,
                operation => ~"start_link",
                message => <<"start_link: ", Text/binary>>
            }},
            permitio:start_link(Options)
        )
     || {Options, Text} <- [
            {
                #{api_key => ~"a b"},
                ~"the option api_key has a space, a line break or another character that no key has"
            },
            {#{api_key => ?KEY, pdp => ~"http://pdp"}, ~"the map of options has no field pdp"},
            {[{api_key, ?KEY}], ~"the options must be a map"}
        ]
    ].

gives_its_warnings_to_the_logger_test() ->
    Self = self(),
    Logger = fun(Level, Report) -> Self ! {Level, Report} end,
    {ok, _} = application:ensure_all_started(ssl),
    {ok, Client} = permitio:start_link(#{
        api_key => ?KEY,
        api_url => ~"http://api.example.com",
        pdp_url => ~"https://cloudpdp.api.permit.io",
        facts_via_pdp => true,
        logger => Logger
    }),
    ok = permitio:stop(Client),
    ?assertEqual(
        [
            {warning, #{
                text => ~"The API URL uses http, so the API key is sent without encryption"
            }},
            {warning, #{
                text => <<
                    "Facts go through the PDP, and the cloud PDP does not serve them. ",
                    "Use the URL of a PDP container"
                >>
            }}
        ],
        received()
    ).

starts_although_the_logger_crashes_test() ->
    {ok, Client} = permitio:start_link(#{
        api_key => ?KEY,
        api_url => ~"http://api.example.com",
        logger => fun(_, _) -> error(crash) end
    }),
    ok = permitio:stop(Client).

%% Under a supervisor

init({supervisor, Specs}) ->
    {ok, {#{strategy => one_for_one, intensity => 1, period => 60}, Specs}}.

a_supervisor_starts_it_again_test() ->
    {Stub, Url} = permitio_stub:start(),
    ok = permitio_stub:plan(Stub, [reply(), reply()]),
    Spec = permitio:child_spec(#{
        name => my_permit, api_key => ?KEY, api_url => Url, scope => #{project => ~"p"}
    }),
    ?assertMatch(#{id := my_permit}, Spec),
    {ok, Supervisor} = supervisor:start_link(?MODULE, {supervisor, [Spec]}),
    View = permitio:with_scope(my_permit, ~"p", ~"e"),
    ?assertMatch({ok, _}, get_user(View)),
    First = whereis(my_permit),
    _ = logged(fun() ->
        exit(First, kill),
        wait_until(fun() -> not lists:member(whereis(my_permit), [First, undefined]) end)
    end),
    ?assertMatch({ok, _}, get_user(View)),
    ok = gen_server:stop(Supervisor),
    ?assertEqual(undefined, whereis(my_permit)),
    ok = permitio_stub:stop(Stub).

has_a_child_spec_that_shows_no_option_test_() ->
    Function = fun() -> ?KEY end,
    [
        {Title, fun() ->
            #{id := Id, start := {permitio, start_link, [Hidden]}} = permitio:child_spec(Options),
            ?assertEqual(ExpectedId, Id),
            ?assertNot(shows_a_secret(Hidden))
        end}
     || {Title, Options, ExpectedId} <- [
            {"a key", #{api_key => ?KEY}, permitio},
            {"a key as a string", #{name => a, api_key => binary_to_list(?KEY)}, a},
            {"a function", #{api_key => Function}, permitio},
            {"a URL with a password", #{pdp_url => ~"http://user:FAKEFAKE@pdp"}, permitio},
            {"a context", #{context => ?CONTEXT}, permitio},
            {"a key under a text", #{~"api_key" => ?KEY}, permitio},
            {"a list", [{api_key, ?KEY}], permitio}
        ]
    ].

starts_with_the_options_of_a_child_spec_test_() ->
    [
        fun() ->
            #{start := {permitio, start_link, [Hidden]}} = permitio:child_spec(Options),
            ?assertEqual(Result, permitio:start_link(Hidden))
        end
     || {Options, Result} <- [
            {[{api_key, ?KEY}], start_error(~"the options must be a map")},
            {
                #{~"api_key" => ?KEY},
                start_error(~"the map of options needs the atom api_key as a key, not a text")
            },
            {
                #{api_key => ?KEY, logger => fun logger:log/3},
                start_error(
                    <<
                        "the option logger must be a function of a level and a report, such as ",
                        "fun logger:log/2"
                    >>
                )
            }
        ]
    ].

starts_with_the_functions_of_a_child_spec_test() ->
    Self = self(),
    #{start := {permitio, start_link, [Hidden]}} = permitio:child_spec(#{
        api_key => fun() -> ?KEY end,
        api_url => fun() -> "http://api.example.com" end,
        logger => fun(Level, _) -> Self ! Level end
    }),
    {ok, Client} = permitio:start_link(Hidden),
    ok = permitio:stop(Client),
    ?assertEqual([warning], received()).

start_error(Text) ->
    {error, #{
        kind => invalid_config,
        operation => ~"start_link",
        message => <<"start_link: ", Text/binary>>
    }}.

%% Views

sends_what_a_view_changes_test() ->
    permitio_fixture:run([reply(), reply(), reply()], fun(Client, Stub) ->
        Other = permitio:with_scope(Client, ~"p2", ~"e2"),
        {ok, _} = get_user(Other),
        {ok, _} = get_user(permitio:with_scope(permitio:with_timeout(Other, 1000), ~"p3", ~"e3")),
        {ok, _} = get_user(Client),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p2/e2/users/ann", none},
                {~"GET", ~"/v2/facts/p3/e3/users/ann", none},
                {~"GET", ~"/v2/facts/p/e/users/ann", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

a_view_changes_only_what_it_names_test() ->
    permitio_fixture:run([{stall, 2000}], fun(Client, _) ->
        View = permitio:with_scope(permitio:with_timeout(Client, 50), ~"p", ~"e"),
        {error, #{kind := timeout, message := Message}} = get_user(View),
        ?assertNotEqual(nomatch, string:find(Message, ~" within 50 ms"))
    end).

reports_a_wrong_view_with_the_next_call_test_() ->
    Wait = <<
        "wait_for_sync must be a number of milliseconds, alone or as {Wait, ignore} or ",
        "{Wait, fail}"
    >>,
    [
        {Title, fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                View = Make(Client),
                ?assertEqual(refused(~"get_user", Text), get_user(View)),
                ?assertEqual(refused(~"get_api_key_scope", Text), permitio:get_scope(View)),
                ?assertEqual([], permitio_stub:requests(Stub))
            end)
        end}
     || {Title, Make, Text} <- [
            {"no time", fun(Client) -> permitio:with_timeout(Client, 0) end,
                ~"the timeout must be a positive number of milliseconds"},
            {"a project that is no text", fun(Client) -> permitio:with_scope(Client, p) end,
                ~"scope.project must be text as a binary, such as ~\"alice\""},
            {"a blank environment", fun(Client) -> permitio:with_scope(Client, ~"p", ~"") end,
                ~"scope.environment is blank"},
            {"an environment with a slash",
                fun(Client) -> permitio:with_scope(Client, ~"p", ~"e/users") end, <<
                    "scope.environment has a slash, a control character, one of \\ ? #, an escape ",
                    "such as %2F, or a semicolon at its end"
                >>},
            {"a wrong wait", fun(Client) -> permitio:wait_for_sync(Client, {5, later}) end, Wait}
        ]
    ].

refused(Operation, Text) ->
    {error, #{
        kind => invalid_argument,
        operation => Operation,
        message => <<Operation/binary, ": ", Text/binary>>
    }}.

refuses_what_is_no_client_test_() ->
    Text = ~"the client must be a process of this node, its name or a view",
    [
        {lists:flatten(io_lib:format("~tp", [Term])), fun() ->
            ?assertEqual(refused(~"get_user", Text), get_user(Term)),
            ?assertEqual(refused(~"get_api_key_scope", Text), permitio:get_scope(Term)),
            ?assertEqual(ok, permitio:stop(Term))
        end}
     || Term <- [
            ~"my_permit",
            "my_permit",
            undefined,
            null,
            nil,
            {my_permit, node()},
            #{},
            permitio:with_timeout(undefined, 1),
            permitio:with_scope(~"my_permit", ~"p"),
            %% A process of another node.
            binary_to_term(
                <<131, 88, 100, 0, 7, "a@b.c.d", 0, 0, 0, 90, 0, 0, 0, 0, 0, 0, 0, 1>>
            )
        ]
    ].

%% Stop

a_name_without_a_process_is_a_stopped_client_test() ->
    ?assertEqual({error, closed(~"get_user", ?NOT_RUNNING)}, get_user(no_such_client)),
    ?assertMatch({error, #{kind := closed}}, permitio:get_scope(no_such_client)),
    ?assertEqual(ok, permitio:stop(no_such_client)).

closed(Operation, Message) ->
    #{kind => closed, operation => Operation, message => Message}.

stops_once_test() ->
    permitio_fixture:run([reply(), reply()], fun(Client, Stub) ->
        View = permitio:with_timeout(Client, 1000),
        {ok, _} = get_user(Client),
        ?assertEqual(ok, permitio:stop(View)),
        {ok, _} = get_user(View),
        ?assertEqual(ok, permitio:stop(Client)),
        ?assertEqual(ok, permitio:stop(Client)),
        ?assertEqual({error, closed(~"get_user", ?NOT_RUNNING)}, get_user(Client)),
        ?assertEqual({error, closed(~"get_user", ?NOT_RUNNING)}, get_user(View)),
        wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end)
    end).

a_stop_ends_the_calls_in_progress_test_() ->
    Known = #{project => ~"p", environment => ~"e"},
    Busy = {reply, 503, [{~"Retry-After", ~"3"}], ~""},
    [
        {Title, fun() ->
            Options = #{name => my_permit, max_retries => 3, scope => Scope},
            permitio_fixture:run(Options, [Step], fun(Client, Stub) ->
                Calls = [in_process(fun() -> timed(fun() -> get_user(my_permit) end) end)],
                wait_until(fun() -> permitio_stub:requests(Stub) =/= [] end),
                timer:sleep(100),
                ok = permitio:stop(Client),
                [{Ms, Result}] = results(Calls),
                ?assertMatch({error, #{kind := closed, operation := ~"get_user"}}, Result),
                ?assert(Ms < 1000, Ms),
                ?assertEqual(1, length(permitio_stub:requests(Stub))),
                wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end)
            end)
        end}
     || {Title, Scope, Step} <- [
            {"that wait for a reply", Known, {stall, 5000}},
            {"that wait for the scope", unset, {stall, 5000}},
            {"that wait for the next attempt", Known, Busy},
            {"that wait for the next attempt to get the scope", unset, Busy}
        ]
    ].

%% Connections

uses_one_connection_for_calls_one_after_the_other_test() ->
    permitio_fixture:run(fun(_) -> reply() end, fun(Client, Stub) ->
        [{ok, _} = get_user(Client) || _ <- lists:seq(1, 100)],
        ?assertEqual(1, permitio_stub:connections(Stub))
    end).

makes_calls_at_the_same_time_test() ->
    permitio_fixture:run(fun(_) -> [{stall, 100}, reply()] end, fun(Client, Stub) ->
        {Ms, Results} = timed(fun() ->
            results([in_process(fun() -> get_user(Client) end) || _ <- lists:seq(1, 20)])
        end),
        ?assertEqual([ok], lists:usort([element(1, Result) || Result <- Results])),
        ?assert(Ms < 1000, Ms),
        ?assertEqual(20, permitio_stub:connections(Stub)),
        ?assertEqual(20, permitio_stub:open_connections(Stub))
    end).

takes_a_new_connection_after_the_server_closed_the_old_one_test() ->
    permitio_fixture:run([reply(), [reply(), drop], reply()], fun(Client, Stub) ->
        {ok, _} = get_user(Client),
        {ok, _} = get_user(Client),
        wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end),
        {ok, _} = get_user(Client),
        ?assertEqual({3, 2}, {
            length(permitio_stub:requests(Stub)), permitio_stub:connections(Stub)
        })
    end).

%% The process of the connection is suspended, so that it learns of the end only after it has the
%% next request. The server did not get that request, so also a create can go to another connection.
takes_another_connection_if_the_server_closed_this_one_unseen_test() ->
    Plan = [[reply(), {stall, 100}, drop], reply()],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, _} = get_user(Client),
        [Connection] = labelled(Client, permitio_connection),
        true = erlang:suspend_process(Connection),
        wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end),
        Caller = in_process(fun() -> create_user(Client, ~"ann") end),
        wait_until(fun() ->
            process_info(Caller, [status, current_function]) =:=
                [{status, waiting}, {current_function, {permitio_http, request, 3}}]
        end),
        true = erlang:resume_process(Connection),
        ?assertMatch([{ok, _}], results([Caller])),
        ?assertEqual({2, 2}, {
            length(permitio_stub:requests(Stub)), permitio_stub:connections(Stub)
        })
    end).

%% The server closes the connection at the moment of the next call. A create that the server may
%% have got is an error, and is never sent a second time.
sends_a_create_once_when_the_server_closes_test_() ->
    {timeout, 30, fun() ->
        permitio_fixture:run(#{max_retries => 3}, fun(_) -> [reply(), drop] end, fun(
            Client, Stub
        ) ->
            Results = [create_user(Client, integer_to_binary(N)) || N <- lists:seq(1, 200)],
            Keys = [Key || {_, _, #{~"key" := Key}} <- permitio_fixture:sent(Stub)],
            ?assertEqual(length(Keys), length(lists:usort(Keys))),
            ?assertEqual([], [Kind || {error, #{kind := Kind}} <- Results, Kind =/= connection]),
            ?assert(length([ok || {ok, _} <- Results]) > 100)
        end)
    end}.

never_uses_a_reply_that_nobody_asked_for_test_() ->
    No = raw(~"{\"allow\":false}"),
    Yes = raw(~"{\"allow\":true}"),
    {timeout, 30, fun() ->
        permitio_fixture:run(fun(_) -> {raw, [No, Yes]} end, fun(Client, _) ->
            Results = [
                begin
                    timer:sleep(Number rem 3),
                    get_user(Client)
                end
             || Number <- lists:seq(1, 200)
            ],
            ?assertEqual([{ok, #{~"allow" => false}}], lists:usort(Results))
        end)
    end}.

frees_the_connections_of_killed_callers_test() ->
    permitio_fixture:run([{stall, 5000} || _ <- lists:seq(1, 20)], fun(Client, Stub) ->
        {links, Before} = process_info(Client, links),
        Callers = [spawn(fun() -> get_user(Client) end) || _ <- lists:seq(1, 20)],
        wait_until(fun() -> length(permitio_stub:requests(Stub)) =:= 20 end),
        [exit(Caller, kill) || Caller <- Callers],
        wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end),
        wait_until(fun() -> process_info(Client, links) =:= {links, Before} end),
        ?assertEqual({monitors, []}, process_info(Client, monitors)),
        %% The record of the state: idle and busy connections.
        State = sys:get_state(Client),
        ?assertEqual({#{api => [], pdp => []}, #{}}, {element(4, State), element(5, State)})
    end).

%% The process of the client is suspended, so that the question waits longer than the caller.
keeps_the_connection_from_a_caller_whose_time_is_over_test() ->
    permitio_fixture:run([reply(), reply()], fun(Client, Stub) ->
        {ok, _} = get_user(Client),
        ok = sys:suspend(Client),
        Deadline = erlang:monotonic_time(millisecond) + 20,
        ?assertEqual({error, timeout}, permitio_client:connection(Client, api, Deadline)),
        ok = sys:resume(Client),
        {ok, _} = get_user(Client),
        ?assertEqual(1, permitio_stub:connections(Stub)),
        ?assertEqual({monitors, []}, process_info(Client, monitors))
    end).

ends_a_call_in_time_if_the_client_does_not_answer_test() ->
    permitio_fixture:run([], fun(Client, _) ->
        ok = sys:suspend(Client),
        {Ms, Result} = timed(fun() -> get_user(permitio:with_timeout(Client, 50)) end),
        ok = sys:resume(Client),
        ?assertEqual(
            {error, #{
                kind => timeout,
                operation => ~"get_user",
                message => ~"get_user: the process of the client did not answer in time"
            }},
            Result
        ),
        ?assert(Ms >= 50 andalso Ms < 1000, Ms)
    end).

ignores_messages_that_it_does_not_know_test() ->
    permitio_fixture:run([reply()], fun(Client, _) ->
        Client ! hello,
        Client ! {'EXIT', spawn(fun() -> ok end), normal},
        ok = gen_server:cast(Client, hello),
        ok = permitio_client:give_back(Client, self()),
        ?assertEqual({error, unknown_request}, gen_server:call(Client, hello)),
        ?assertMatch({ok, _}, get_user(Client))
    end).

%% The scope of the key

returns_the_scope_test_() ->
    Set = #{project => ~"p", environment => ~"e"},
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [], fun(Client, Stub) ->
                ?assertEqual({ok, Scope}, permitio:get_scope(View(Client))),
                ?assertEqual([], permitio_stub:requests(Stub))
            end)
        end}
     || {Title, Options, View, Scope} <- [
            {"of the options", #{scope => Set}, fun(Client) -> Client end, Set},
            {"of the options, only a project", #{scope => #{project => ~"p"}},
                fun(Client) -> Client end, #{project => ~"p", environment => null}},
            {"of a view", #{scope => unset},
                fun(Client) -> permitio:with_scope(Client, ~"x", ~"y") end, #{
                    project => ~"x", environment => ~"y"
                }},
            {"of a view, only a project", #{scope => Set},
                fun(Client) -> permitio:with_scope(Client, ~"x") end, #{
                    project => ~"x", environment => null
                }}
        ]
    ].

asks_for_the_scope_of_the_key_once_test() ->
    permitio_fixture:run(#{scope => unset}, [{reply, 200, ?SCOPE}, reply()], fun(Client, Stub) ->
        Scope = #{project => ~"p", environment => ~"e"},
        ?assertEqual({ok, Scope}, permitio:get_scope(Client)),
        ?assertEqual({ok, Scope}, permitio:get_scope(permitio:with_timeout(Client, 1000))),
        {ok, _} = get_user(Client),
        ?assertEqual(
            [{~"GET", ?SCOPE_PATH, none}, {~"GET", ~"/v2/facts/p/e/users/ann", none}],
            permitio_fixture:sent(Stub)
        )
    end).

many_callers_share_one_lookup_test_() ->
    [
        {Title, fun() ->
            Plan = fun
                (#{target := ?SCOPE_PATH}) -> [{stall, 50}, {reply, 200, Reply}];
                (_) -> reply()
            end,
            permitio_fixture:run(#{scope => unset}, Plan, fun(Client, Stub) ->
                Calls = [in_process(fun() -> get_user(Client) end) || _ <- lists:seq(1, 50)],
                Kinds = [
                    case Result of
                        {ok, _} -> ok;
                        {error, #{kind := Kind}} -> Kind
                    end
                 || Result <- results(Calls)
                ],
                ?assertEqual([Expected], lists:usort(Kinds)),
                ?assertEqual(1, lookups(Stub))
            end)
        end}
     || {Title, Reply, Expected} <- [
            {"with a scope", ?SCOPE, ok}, {"with a wrong reply", #{}, unexpected_response}
        ]
    ].

refuses_a_wrong_reply_with_the_scope_test_() ->
    [
        ?_test(
            permitio_fixture:run(#{scope => unset}, [{reply, 200, Reply}], fun(Client, _) ->
                {error, #{kind := Kind, operation := Operation, message := Message}} =
                    get_user(Client),
                ?assertEqual(unexpected_response, Kind),
                ?assertEqual(~"get_api_key_scope", Operation),
                ?assertNotEqual(nomatch, string:find(Message, Text))
            end)
        )
     || {Reply, Text} <- [
            {#{}, ~"organization_id is not there as text"},
            {[], ~"organization_id is not there as text"},
            {#{organization_id => 1}, ~"organization_id is not there as text"},
            {#{organization_id => ~"o", project_id => 1}, ~"project_id is not text"},
            {#{organization_id => ~"o", environment_id => [~"e"]}, ~"environment_id is not text"},
            {maps:remove(project_id, ?SCOPE), ~"project_id is not there, but environment_id is"},
            {maps:put(project_id, null, ?SCOPE), ~"project_id is not there, but environment_id is"},
            {maps:put(project_id, ~"", ?SCOPE), ~"project_id is blank"},
            {maps:put(environment_id, ~" ", ?SCOPE), ~"environment_id is blank"},
            {maps:put(project_id, ~"a/b", ?SCOPE), ~"project_id has a slash"}
        ]
    ].

does_not_keep_a_scope_that_no_call_can_use_test() ->
    Plan = [{reply, 200, maps:put(project_id, null, ?SCOPE)}, {reply, 200, ?SCOPE}, reply()],
    permitio_fixture:run(#{scope => unset}, Plan, fun(Client, _) ->
        ?assertMatch({error, #{kind := unexpected_response}}, get_user(Client)),
        ?assertMatch({ok, _}, get_user(Client))
    end).

does_not_keep_a_failed_lookup_test() ->
    Plan = [{reply, 401, #{error_code => ~"BAD"}}, {reply, 200, ?SCOPE}, reply()],
    permitio_fixture:run(#{scope => unset}, Plan, fun(Client, _) ->
        ?assertMatch(
            {error, #{kind := unauthorized, operation := ~"get_api_key_scope", code := ~"BAD"}},
            get_user(Client)
        ),
        ?assertMatch({ok, _}, get_user(Client))
    end).

says_which_part_of_the_scope_is_missing_test_() ->
    [
        {binary_to_list(Text), fun() ->
            permitio_fixture:run(#{scope => unset}, [{reply, 200, Reply}], fun(Client, _) ->
                ?assertEqual(
                    refused(
                        ~"get_user",
                        <<"this call needs ", Text/binary, ", and neither the API key nor the ",
                            "scope of this client has one. Use permitio:with_scope/3">>
                    ),
                    get_user(Client)
                )
            end)
        end}
     || {Reply, Text} <- [
            {maps:remove(environment_id, ?SCOPE), ~"an environment"},
            {#{organization_id => ~"o", project_id => null}, ~"a project"}
        ]
    ].

%% The first caller has little time and the second one has more, so that a second lookup follows.
looks_up_again_for_a_caller_with_time_left_test() ->
    Plan = [{stall, 5000}, {reply, 200, ?SCOPE}, reply()],
    permitio_fixture:run(#{scope => unset}, Plan, fun(Client, Stub) ->
        Short = in_process(fun() -> get_user(permitio:with_timeout(Client, 100)) end),
        wait_until(fun() -> lookups(Stub) =:= 1 end),
        Long = in_process(fun() -> get_user(permitio:with_timeout(Client, 3000)) end),
        ?assertMatch(
            [{error, #{kind := timeout, operation := ~"get_user"}}, {ok, _}],
            results([
                Short, Long
            ])
        ),
        ?assertEqual(2, lookups(Stub))
    end).

%% The server never answers the first lookup, which has the time limit of the killed caller.
looks_up_again_after_its_caller_was_killed_test_() ->
    [
        {Title, fun() ->
            Plan = [{stall, 5000}, {reply, 200, ?SCOPE}, reply()],
            permitio_fixture:run(#{scope => unset}, Plan, fun(Client, Stub) ->
                First = spawn(fun() -> get_user(permitio:with_timeout(Client, 3000)) end),
                wait_until(fun() -> lookups(Stub) =:= 1 end),
                Second = in_process(fun() ->
                    timer:sleep(Pause),
                    timed(fun() -> get_user(permitio:with_timeout(Client, Limit)) end)
                end),
                timer:sleep(100),
                exit(First, kill),
                [{Ms, Result}] = results([Second]),
                ?assertMatch({ok, _}, Result),
                ?assert(Ms < 1500, Ms),
                ?assertEqual(2, lookups(Stub)),
                ?assertEqual({monitors, []}, process_info(Client, monitors))
            end)
        end}
     || {Title, Pause, Limit} <- [
            {"for a caller that waits already", 0, 2000},
            {"for a caller that waits already and has more time", 0, 9000},
            {"for a later caller", 200, 2000}
        ]
    ].

ends_a_lookup_that_nobody_waits_for_test() ->
    permitio_fixture:run(#{scope => unset}, fun(_) -> {stall, 5000} end, fun(Client, Stub) ->
        Callers = [spawn(fun() -> get_user(Client) end) || _ <- lists:seq(1, 20)],
        wait_until(fun() -> lookups(Stub) =:= 1 end),
        timer:sleep(100),
        [exit(Caller, kill) || Caller <- Callers],
        wait_until(fun() -> labelled(Client, permitio_scope_lookup) =:= [] end),
        wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end),
        ?assertEqual({monitors, []}, process_info(Client, monitors))
    end).

keeps_the_lookup_if_another_caller_was_killed_test() ->
    Plan = [[{stall, 300}, {reply, 200, ?SCOPE}], reply()],
    permitio_fixture:run(#{scope => unset}, Plan, fun(Client, Stub) ->
        First = in_process(fun() -> get_user(Client) end),
        wait_until(fun() -> lookups(Stub) =:= 1 end),
        Others = [spawn(fun() -> get_user(Client) end) || _ <- lists:seq(1, 20)],
        timer:sleep(100),
        [exit(Other, kill) || Other <- Others],
        ?assertMatch([{ok, _}], results([First])),
        ?assertEqual(1, lookups(Stub))
    end).

%% The first caller has no time for the next attempt, and the second one has. The time of the second
%% one shows that the wait of the server counts for the new lookup too.
sends_a_failed_lookup_again_for_a_caller_with_time_left_test_() ->
    [
        {Title, fun() ->
            Options = #{scope => unset, max_retries => 1},
            Plan = [Failure, {reply, 200, ?SCOPE}, reply()],
            permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
                [First, {Ms, Second}] = two_callers(Client, Stub),
                ?assertMatch({_, {error, #{kind := Kind}}}, First),
                ?assertMatch({ok, _}, Second),
                ?assert(Ms >= 1000 andalso Ms < 2000, Ms),
                ?assertEqual(2, lookups(Stub))
            end)
        end}
     || {Title, Failure, Kind} <- [
            {"status 503", late({reply, 503, [{~"Retry-After", ~"1"}], ~""}), server},
            {"status 429", late({reply, 429, [{~"Retry-After", ~"1"}], ~""}), rate_limited}
        ]
    ].

%% The wait before the next attempt is random. In most runs it is too long for the first caller, and
%% in all of them the second one has the time for it. If the wait ends just before the time of the
%% first caller, that attempt can end without an answer, and then there is a third one.
sends_a_lost_lookup_again_for_a_caller_with_time_left_test() ->
    Lookups = counters:new(1, []),
    Plan = fun
        (#{target := ?SCOPE_PATH}) ->
            ok = counters:add(Lookups, 1, 1),
            case counters:get(Lookups, 1) of
                1 -> [{stall, 380}, drop];
                _ -> {reply, 200, ?SCOPE}
            end;
        (_) ->
            reply()
    end,
    permitio_fixture:run(#{scope => unset, max_retries => 1}, Plan, fun(Client, Stub) ->
        [_, {_, Second}] = two_callers(Client, Stub),
        ?assertMatch({ok, _}, Second),
        ?assert(lists:member(lookups(Stub), [2, 3]), lookups(Stub))
    end).

a_final_failure_of_the_lookup_is_for_all_callers_test_() ->
    [
        {Title, fun() ->
            Options = #{scope => unset, max_retries => Retries},
            permitio_fixture:run(Options, [late(Failure)], fun(Client, Stub) ->
                [{_, First}, {_, Second}] = two_callers(Client, Stub),
                ?assertMatch({error, #{kind := Kind}}, First),
                ?assertEqual(First, Second),
                ?assertEqual(1, lookups(Stub))
            end)
        end}
     || {Title, Retries, Failure, Kind} <- [
            {"a wrong key", 3, {reply, 401, #{}}, unauthorized},
            {"no repeats left", 0, {reply, 503, [{~"Retry-After", ~"1"}], ~""}, server},
            {"a wait that is too long", 3, {reply, 503, [{~"Retry-After", ~"61"}], ~""}, server}
        ]
    ].

%% The first one has 400 ms and starts the lookup. The second one has 5 s and waits for it.
two_callers(Client, Stub) ->
    Call = fun(Timeout) ->
        in_process(fun() ->
            timed(fun() -> get_user(permitio:with_timeout(Client, Timeout)) end)
        end)
    end,
    First = Call(400),
    wait_until(fun() -> lookups(Stub) =:= 1 end),
    results([First, Call(5000)]).

late(Action) ->
    [{stall, 200}, Action].

a_lookup_and_its_call_have_one_time_limit_test() ->
    Plan = [[{stall, 300}, {reply, 200, ?SCOPE}], {stall, 5000}],
    permitio_fixture:run(#{scope => unset, timeout => 400}, Plan, fun(Client, _) ->
        {Ms, Result} = timed(fun() -> get_user(Client) end),
        ?assertMatch({error, #{kind := timeout}}, Result),
        ?assert(Ms >= 400 andalso Ms < 700, Ms)
    end).

a_lookup_without_a_result_is_an_error_for_all_test() ->
    permitio_fixture:run(#{scope => unset}, [{stall, 5000}], fun(Client, Stub) ->
        Calls = [in_process(fun() -> get_user(Client) end) || _ <- lists:seq(1, 5)],
        wait_until(fun() -> lookups(Stub) =:= 1 end),
        {links, Links} = process_info(Client, links),
        [Lookup] = [
            Pid
         || Pid <- Links, process_info(Pid, label) =:= {label, permitio_scope_lookup}
        ],
        exit(Lookup, kill),
        ?assertEqual(
            [
                {error, #{
                    kind => unexpected_response,
                    operation => ~"get_user",
                    message =>
                        ~"get_user: the lookup of the scope of the API key ended without a result"
                }}
            ],
            lists:usort(results(Calls))
        ),
        wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end)
    end).

%% Secrets

shows_no_secret_when_printed_test() ->
    Options = #{context => ?CONTEXT, logger => fun logger:log/2},
    permitio_fixture:run(Options, [reply()], fun(Client, _) ->
        {ok, _} = get_user(Client),
        View = permitio:with_scope(Client, ~"p", ~"e"),
        ok = sys:log(Client, true),
        {ok, Settings} = permitio_client:settings(Client, 1000),
        [
            ?assertNot(shows_a_secret(Term), Term)
         || Term <- [
                Client,
                View,
                Settings,
                sys:get_state(Client),
                sys:get_status(Client),
                sys:log(Client, get),
                process_info(Client),
                process_info(Client, [messages, dictionary, backtrace, label])
            ]
        ]
    end).

shows_neither_its_state_nor_its_messages_test() ->
    permitio_fixture:run([], fun(Client, _) ->
        Status = io_lib:format("~tp", [sys:get_status(Client)]),
        ?assertEqual(nomatch, string:find(Status, "127.0.0.1")),
        ok = sys:suspend(Client),
        Client ! ~"a message that waits",
        ?assertEqual(
            [{messages, []}, {dictionary, []}, {backtrace, <<>>}],
            process_info(Client, [messages, dictionary, backtrace])
        ),
        ok = sys:resume(Client)
    end).

a_crash_report_shows_no_secret_test_() ->
    [
        {Title, fun() ->
            Options = #{api_key => ?KEY, api_url => ~"http://127.0.0.1:1", context => ?CONTEXT},
            Events = logged(fun() ->
                {Pid, Monitor} = spawn_monitor(fun() ->
                    _ = process_flag(trap_exit, true),
                    {ok, Client} = permitio:start_link(Options),
                    Crash(Client),
                    receive
                        {'EXIT', Client, _} -> ok
                    end
                end),
                receive
                    {'DOWN', Monitor, process, Pid, Reason} -> ?assertEqual(normal, Reason)
                end
            end),
            ?assert(length(Events) >= 2, Events),
            [?assertNot(shows_a_secret(Event), Event) || Event <- Events],
            [?assertNot(shows_a_secret(as_text(Event)), Event) || Event <- Events]
        end}
     || {Title, Crash} <- [
            {"with its state", fun(Client) -> gen_server:stop(Client, broken, 1000) end},
            {"in a function", fun(Client) ->
                _ = sys:replace_state(Client, fun(State) -> setelement(4, State, broken) end),
                {error, closed} = permitio_client:connection(
                    Client, api, erlang:monotonic_time(millisecond) + 1000
                )
            end}
        ]
    ].

a_report_of_a_supervisor_shows_no_secret_test() ->
    Spec = permitio:child_spec(#{api_key => ?KEY, pdp_url => ~"http://user:FAKEFAKE@pdp"}),
    Events = logged(fun() ->
        {Pid, Monitor} = spawn_monitor(fun() ->
            _ = process_flag(trap_exit, true),
            {error, _} = supervisor:start_link(?MODULE, {supervisor, [Spec]})
        end),
        receive
            {'DOWN', Monitor, process, Pid, Reason} -> ?assertEqual(normal, Reason)
        end
    end),
    ?assertNotEqual([], [Label || #{msg := {report, #{label := {supervisor, Label}}}} <- Events]),
    [?assertNot(shows_a_secret(Event), Event) || Event <- Events],
    [?assertNot(shows_a_secret(as_text(Event)), Event) || Event <- Events].

%% Every call, result and message of a process that makes a call and gets a good reply.
a_trace_of_the_caller_does_not_show_the_key_test() ->
    Plan = [{reply, 200, ?SCOPE}, reply(), reply()],
    permitio_fixture:run(#{scope => unset}, Plan, fun(Client, _) ->
        Seen = traced(fun() ->
            {ok, _} = get_user(Client),
            {ok, _} = create_user(Client, ~"ann")
        end),
        ?assert(length(Seen) > 100, length(Seen)),
        ?assertNot(shows_a_secret(Seen))
    end).

traced(Fun) ->
    Tracer = spawn_link(fun() -> collect([]) end),
    {Caller, Monitor} = spawn_monitor(fun() ->
        receive
            go -> Fun()
        end
    end),
    _ = application:load(permitio),
    {ok, Modules} = application:get_key(permitio, modules),
    Pattern = fun(Match) ->
        [
            begin
                {module, Module} = code:ensure_loaded(Module),
                erlang:trace_pattern({Module, '_', '_'}, Match, [local])
            end
         || Module <- Modules
        ]
    end,
    1 = erlang:trace(Caller, true, [call, send, 'receive', {tracer, Tracer}]),
    _ = Pattern([{'_', [], [{return_trace}]}]),
    Caller ! go,
    receive
        {'DOWN', Monitor, process, Caller, Reason} -> ?assertEqual(normal, Reason)
    end,
    _ = Pattern(false),
    Delivered = erlang:trace_delivered(all),
    receive
        {trace_delivered, all, Delivered} -> ok
    end,
    Tracer ! {seen, self()},
    receive
        {Tracer, Seen} -> Seen
    end.

collect(Seen) ->
    receive
        {seen, From} -> From ! {self(), Seen};
        Event -> collect([Event | Seen])
    end.

%% Helpers

%% The processes with this label that the client is linked to.
labelled(Client, Label) ->
    {links, Links} = process_info(Client, links),
    [Pid || Pid <- Links, is_pid(Pid), process_info(Pid, label) =:= {label, Label}].

get_user(Client) ->
    permitio_call:run(Client, #{
        operation => ~"get_user",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
        args => #{user_id => ~"ann"},
        server => facts,
        reply => any
    }).

create_user(Client, Key) ->
    permitio_call:run(Client, #{
        operation => ~"create_user",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/users",
        body => fun(_) -> #{~"key" => Key} end,
        server => facts,
        reply => any
    }).

reply() ->
    {reply, 200, #{}}.

raw(Body) ->
    [~"HTTP/1.1 200 OK\r\nContent-Length: ", integer_to_binary(byte_size(Body)), ~"\r\n\r\n", Body].

lookups(Stub) ->
    length([lookup || #{target := ?SCOPE_PATH} <- permitio_stub:requests(Stub)]).

shows_a_secret(Term) ->
    string:find(io_lib:format("~tp", [Term]), "FAKEFAKE") =/= nomatch.

timed(Fun) ->
    timer:tc(Fun, millisecond).

in_process(Fun) ->
    Self = self(),
    spawn_link(fun() -> Self ! {self(), Fun()} end).

results(Processes) ->
    [
        receive
            {Process, Result} -> Result
        after 10000 -> error({no_result, Process})
        end
     || Process <- Processes
    ].

received() ->
    receive
        Message -> [Message | received()]
    after 0 -> []
    end.

wait_until(Check) ->
    wait_until(Check, 400).

wait_until(Check, 0) ->
    error({still_false, Check});
wait_until(Check, Times) ->
    case Check() of
        true ->
            ok;
        false ->
            timer:sleep(5),
            wait_until(Check, Times - 1)
    end.

%% The events of `logger` while Fun runs. The other handlers get none of them.
logged(Fun) ->
    Events = ets:new(events, [public, ordered_set]),
    Others = logger:get_handler_ids(),
    Silence = fun(Handler) ->
        logger:add_handler_filter(Handler, ?MODULE, {fun(_, _) -> stop end, none})
    end,
    ok = lists:foreach(fun(Handler) -> ok = Silence(Handler) end, Others),
    ok = logger:add_handler(?MODULE, ?MODULE, #{config => Events}),
    try
        _ = Fun(),
        [Event || {_, Event} <- ets:tab2list(Events)]
    after
        ok = logger:remove_handler(?MODULE),
        [ok = logger:remove_handler_filter(Handler, ?MODULE) || Handler <- Others]
    end.

log(Event, #{config := Events}) ->
    ets:insert(Events, {erlang:unique_integer([monotonic]), Event}).

as_text(Event) ->
    unicode:characters_to_binary(logger_formatter:format(Event, #{})).
