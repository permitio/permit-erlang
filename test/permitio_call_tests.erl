-module(permitio_call_tests).

-include_lib("eunit/include/eunit.hrl").

-define(KEY, ~"permit_key_FAKEFAKEFAKE").
-define(USERS, ~"/v2/facts/{proj_id}/{env_id}/users").
-define(USER, ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}").
-define(VIA_PDP, #{facts_via_pdp => true, scope => unset}).
-define(SCOPE_REPLY, #{organization_id => ~"o", project_id => ~"p", environment_id => ~"e"}).

%% What is sent

sends_only_the_headers_that_it_needs_test_() ->
    Otp = list_to_binary(erlang:system_info(otp_release)),
    Version = permitio_config:version(),
    Always = [
        {~"Accept", ~"application/json"},
        {~"Authorization", <<"Bearer ", ?KEY/binary>>},
        {~"User-Agent", <<"permit-erlang/", Version/binary, " (OTP ", Otp/binary, ")">>},
        {~"X-Permit-SDK-Language", ~"erlang"},
        {~"X-Permit-SDK-Version", <<"erlang:", Version/binary>>}
    ],
    Empty = [{~"Content-Length", ~"0"}],
    Json = [{~"Content-Length", ~"10"}, {~"Content-Type", ~"application/json"}],
    Body = #{body => fun(_) -> #{~"a" => ~"é"} end},
    [
        {lists:concat([Method, Title]), fun() ->
            permitio_fixture:run([reply()], fun(Client, Stub) ->
                Request = maps:merge(#{operation => ~"x", method => Method, path => ~"/x"}, More),
                ?assertEqual(ok, permitio_call:run(Client, Request)),
                [#{headers := Headers, body := Sent}] = permitio_stub:requests(Stub),
                {value, {~"Host", <<"127.0.0.1:", _/binary>>}, Others} =
                    lists:keytake(~"Host", 1, Headers),
                ?assertEqual(lists:sort(Always ++ Expected), lists:sort(Others)),
                ?assertEqual(SentBody, Sent)
            end)
        end}
     || {Method, Title, More, Expected, SentBody} <- [
            {get, "", #{}, [], ~""},
            {delete, "", #{}, [], ~""},
            {delete, " with a body", Body, Json, ~"{\"a\":\"é\"}"},
            {post, "", #{}, Empty, ~""},
            {put, "", #{}, Empty, ~""},
            {patch, "", #{}, Empty, ~""},
            {post, " with a body", Body, Json, ~"{\"a\":\"é\"}"}
        ]
    ].

names_an_ipv6_host_in_brackets_test() ->
    with_stub(inet6, [reply()], fun(Stub, Url) ->
        with_client(#{api_url => Url}, fun(Client) ->
            {ok, _} = get_user(Client),
            <<"http://", Host/binary>> = Url,
            ?assertMatch(<<"[::1]:", _/binary>>, Host),
            ?assertEqual([Host], permitio_fixture:header(Stub, ~"host"))
        end)
    end).

asks_the_api_and_the_pdp_under_the_paths_of_their_urls_test() ->
    with_stub(tcp, [reply(), reply()], fun(Stub, Url) ->
        Options = #{api_url => <<Url/binary, "/api/">>, pdp_url => <<Url/binary, "/a/pdp">>},
        with_client(Options, fun(Client) ->
            {ok, _} = get_user(Client),
            ok = permitio_call:run(Client, #{
                operation => ~"check", method => post, path => ~"/allowed", server => pdp
            }),
            ?assertEqual(
                [
                    {~"GET", ~"/api/v2/facts/p/e/users/ann", none},
                    {~"POST", ~"/a/pdp/allowed", none}
                ],
                permitio_fixture:sent(Stub)
            )
        end)
    end).

puts_arguments_and_options_into_the_target_test() ->
    permitio_fixture:run([reply()], fun(Client, Stub) ->
        ok = permitio_call:run(Client, #{
            operation => ~"x",
            method => get,
            path => ~"/v2/schema/{proj_id}/{env_id}/a/{resource_id}/roles/{role_id}",
            %% A name of the scope in the arguments comes before the scope.
            args => #{resource_id => ~"a b|c", role_id => ~"é", env_id => ~"other"},
            options => {[{search, text}, {tenant, texts}], #{
                tenant => [~"t&1", ~"t"], search => ~"?"
            }}
        }),
        ?assertEqual(
            [
                {
                    ~"GET",
                    ~"/v2/schema/p/other/a/a%20b%7Cc/roles/%C3%A9?search=%3F&tenant=t%261&tenant=t",
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

makes_the_body_from_a_model_or_a_function_test_() ->
    Tenant = {{model, tenant_create}, ~"tenant", #{key => ~"t", name => ~"T"}},
    Json = #{~"key" => ~"t", ~"name" => ~"T"},
    [
        {Title, fun() ->
            Options = #{default_tenant => ~"main", context => #{a => 1}},
            permitio_fixture:run(Options, [reply()], fun(Client, Stub) ->
                Request = #{operation => ~"x", method => post, path => ~"/x"},
                ok = permitio_call:run(Client, maps:merge(Request, More)),
                ?assertEqual([{~"POST", ~"/x", Expected}], permitio_fixture:sent(Stub))
            end)
        end}
     || {Title, More, Expected} <- [
            {"a model", #{body => Tenant}, Json},
            {"a model in a field", #{body => Tenant, field => ~"tenant"}, #{~"tenant" => Json}},
            {"a list", #{body => {{list, string}, ~"keys", [~"a"]}}, [~"a"]},
            {"a function of the settings",
                #{
                    body => fun(#{default_tenant := Default, context := Context}) ->
                        #{~"tenant" => Default, ~"context" => Context()}
                    end
                },
                #{~"tenant" => ~"main", ~"context" => #{~"a" => 1}}}
        ]
    ].

adds_headers_that_depend_on_the_body_test() ->
    permitio_fixture:run([reply()], fun(Client, Stub) ->
        ok = permitio_call:run(Client, #{
            operation => ~"check",
            method => post,
            path => ~"/allowed",
            server => pdp,
            body => fun(_) -> #{~"tenant" => ~"t"} end,
            headers => fun(#{~"tenant" := Tenant}) -> [{~"X-Tenant-ID", Tenant}] end
        }),
        ?assertEqual([~"t"], permitio_fixture:header(Stub, ~"x-tenant-id"))
    end).

sends_a_token_in_place_of_the_key_test_() ->
    [
        ?_test(
            permitio_fixture:run([reply(), reply()], fun(Client, Stub) ->
                ok = permitio_call:run(Client, with_token(Token)),
                {ok, _} = get_user(Client),
                ?assertEqual(
                    [~"Bearer token-1", <<"Bearer ", ?KEY/binary>>],
                    permitio_fixture:header(Stub, ~"authorization")
                )
            end)
        )
     || Token <- [~"token-1", permitio_hidden:wrap(~"token-1")]
    ].

with_token(Token) ->
    #{operation => ~"x", method => get, path => ~"/x", token => Token}.

%% What is refused, in this order, before anything is sent

refuses_before_it_sends_test_() ->
    Bad = fun(Text) -> fun(_) -> permitio_codec:refuse(~"it", Text) end end,
    Unscoped = #{
        operation => ~"x",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
        args => #{user_id => ~"a"}
    },
    [
        {binary_to_list(Text), fun() ->
            permitio_fixture:run(#{scope => unset}, [], fun(Client, Stub) ->
                ?assertEqual(
                    {error, #{
                        kind => invalid_argument,
                        operation => ~"x",
                        message => <<"x: ", Text/binary>>
                    }},
                    permitio_call:run(Client, maps:merge(Unscoped, More))
                ),
                ?assertEqual([], permitio_stub:requests(Stub))
            end)
        end}
     || {More, Text} <- [
            {#{body => Bad(~"is wrong"), check => Bad(~"is late")}, ~"it is wrong"},
            {
                #{body => fun(_) -> null end, check => Bad(~"is late"), args => #{user_id => ~""}},
                ~"it is late"
            },
            {
                #{body => {{model, tenant_create}, ~"tenant", #{key => ~"t"}}},
                ~"tenant needs the field name"
            },
            {#{args => #{user_id => ~""}, options => {[], []}}, ~"user_id is blank"},
            {#{options => {[], []}, token => ~""}, ~"the options must be a map"},
            {#{options => {[{role, text}], #{rol => ~"a"}}}, ~"the options have no rol"},
            {#{token => ~""}, ~"elements_token is blank"},
            {#{token => 1}, ~"elements_token must be text as a binary, such as ~\"alice\""},
            {#{token => ~"a\r\nX: y"}, <<
                "elements_token has a space, a line break or another character that no token has"
            >>},
            {#{headers => Bad(~"has no header")}, ~"it has no header"},
            {#{secrets => Bad(~"has no secret")}, ~"it has no secret"}
        ]
    ].

%% Replies

reads_a_reply_test_() ->
    Tenant = #{~"key" => ~"t", ~"name" => ~"T"},
    [
        {Title, fun() ->
            permitio_fixture:run([{reply, Status, Json}], fun(Client, _) ->
                {ok, Result} = permitio_call:run(Client, #{
                    operation => ~"x", method => post, path => ~"/x", reply => Reply
                }),
                ?assertEqual(Expected, permitio:reveal(Result))
            end)
        end}
     || {Title, Status, Json, Reply, Expected} <- [
            {"any value", 200, [1, null], any, [1, null]},
            {"a type", 201, [~"a"], {list, string}, [~"a"]},
            {"a model", 200, Tenant, {model, tenant_summary}, #{
                key => ~"t", name => ~"T", description => null, attributes => #{}
            }},
            {"the items of a page in a field", 200, #{roles => #{data => [~"a"], total_count => 1}},
                {items, ~"roles", string}, [~"a"]},
            {"the items of a field", 200, #{roles => [~"a"]}, {items, ~"roles", string}, [~"a"]},
            {"a function of the status", 202, ~"a", fun(Value, Code) -> {Value, Code} end, {
                ~"a", 202
            }}
        ]
    ].

does_not_read_a_reply_that_nobody_wants_test_() ->
    [
        ?_test(
            permitio_fixture:run([Reply], fun(Client, _) ->
                ?assertEqual(ok, delete_user(Client))
            end)
        )
     || Reply <- [{reply, 204, [], ~""}, {reply, 200, [], ~"no JSON"}, {reply, 200, #{a => 1}}]
    ].

refuses_a_reply_that_it_cannot_use_test_() ->
    Deep = [binary:copy(~"[", 1000), binary:copy(~"]", 1000)],
    [
        {Title, fun() ->
            Id = [{~"X-Request-ID", ~"r1"}],
            permitio_fixture:run([{reply, 200, Id, Body}], fun(Client, _) ->
                {error, Error} = permitio_call:run(Client, #{
                    operation => ~"x", method => get, path => ~"/x", reply => Reply
                }),
                #{message := Message} = Error,
                ?assertEqual(
                    #{
                        kind => unexpected_response,
                        operation => ~"x",
                        status => 200,
                        request_id => ~"r1"
                    },
                    maps:remove(message, Error)
                ),
                ?assertMatch(<<"x: unexpected reply with status 200 from ", _/binary>>, Message),
                ?assertNotEqual(nomatch, string:find(Message, <<": ", Text/binary>>), Message)
            end)
        end}
     || {Title, Body, Reply, Text} <- [
            {"empty", ~"", any, ~"the body is empty or cut"},
            {"cut", ~"{\"a\":", any, ~"the body is empty or cut"},
            {"no JSON", ~"<html>", any, ~"the body is not valid JSON"},
            {"more than one value", ~"{}{}", any, ~"the body has text after its JSON"},
            {"a name twice", ~"{\"a\":1,\"a\":2}", any, ~"an object has the same name twice"},
            {"too deep", Deep, any, ~"the body is nested too deeply"},
            {"a long number", binary:copy(~"1", 1001), any,
                ~"the body has a number with too many digits"},
            {"another type", ~"{\"key\":1}", {model, tenant_summary}, ~"key"},
            {"a refusal of a function", ~"{}",
                fun(_, _) -> permitio_codec:unexpected(~"allow", ~"is missing") end,
                ~"allow is missing"},
            {"no field with items", ~"{}", {items, ~"roles", any}, ~"roles is missing"},
            {"no list in the field", ~"{\"roles\":1}", {items, ~"roles", any},
                ~"the reply is no page"}
        ]
    ].

does_not_follow_a_redirect_test() ->
    Reply = {reply, 302, [{~"Location", ~"http://127.0.0.1:1/"}], ~""},
    permitio_fixture:run([Reply], fun(Client, _) ->
        ?assertMatch({error, #{kind := unexpected_response, status := 302}}, get_user(Client))
    end).

returns_the_error_of_the_server_test() ->
    Body = #{id => ~"r1", error_code => ~"DUPLICATE_ENTITY", message => ~"It is there"},
    permitio_fixture:run([{reply, 409, Body}], fun(Client, _) ->
        ?assertEqual(
            {error, #{
                kind => conflict,
                operation => ~"create_user",
                message =>
                    ~"create_user: status 409 DUPLICATE_ENTITY: It is there (request r1)",
                status => 409,
                code => ~"DUPLICATE_ENTITY",
                detail => ~"It is there",
                request_id => ~"r1"
            }},
            create_user(Client)
        )
    end).

names_the_server_that_did_not_answer_test_() ->
    [
        ?_test(
            permitio_fixture:run([drop], fun(Client, _) ->
                {error, #{kind := connection, message := Message}} = permitio_call:run(Client, #{
                    operation => ~"x", method => post, path => ~"/x", server => Server
                }),
                ?assertNotEqual(nomatch, string:find(Message, Name))
            end)
        )
     || {Server, Name} <- [{api, ~"the Permit API at http://"}, {pdp, ~"the PDP at http://"}]
    ].

takes_the_secrets_of_the_call_out_of_an_error_test() ->
    Key = ~"key-FAKE",
    Secrets = [Key, ~"token-FAKE", ~"marked-FAKE", ~"from-the-function-FAKE"],
    Body = #{message => iolist_to_binary(lists:join(~" and ", Secrets))},
    permitio_fixture:run(#{api_key => Key}, [{reply, 422, Body}], fun(Client, _) ->
        {error, #{detail := Detail} = Error} = permitio_call:run(Client, #{
            operation => ~"x",
            method => post,
            path => ~"/x",
            token => ~"token-FAKE",
            field => ~"config",
            body => {{model, proxy_config_create}, ~"config", #{
                key => ~"k", name => ~"n", secret => ~"marked-FAKE"
            }},
            secrets => fun(#{~"config" := #{~"key" := ~"k"}}) -> [~"from-the-function-FAKE"] end
        }),
        ?assertEqual(~"[REDACTED] and [REDACTED] and [REDACTED] and [REDACTED]", Detail),
        ?assertEqual(nomatch, string:find(io_lib:format("~tp", [Error]), "FAKE"))
    end).

%% What is sent again

sends_again_by_the_rule_test_() ->
    [
        {lists:flatten(io_lib:format("~p ~p ~tp", [Method, First, Rule])), fun() ->
            Options = #{max_retries => 3, max_backoff => 1},
            permitio_fixture:run(Options, fun(_) -> First end, fun(Client, Stub) ->
                Request = #{operation => ~"x", method => Method, path => ~"/x"},
                {error, _} = permitio_call:run(Client, maps:merge(Request, Rule)),
                ?assertEqual(Count, length(permitio_stub:requests(Stub)))
            end)
        end}
     || {Method, First, Rule, Count} <- [
            {get, drop, #{}, 4},
            {put, drop, #{}, 4},
            {delete, drop, #{}, 4},
            {post, drop, #{}, 1},
            {patch, drop, #{}, 1},
            {post, {reply, 503, #{}}, #{}, 1},
            {post, {reply, 429, #{}}, #{}, 4},
            {get, {reply, 503, #{}}, #{}, 4},
            {get, {reply, 400, #{}}, #{}, 1},
            {get, drop, #{resend => never}, 1},
            {post, drop, #{resend => if_failed}, 4},
            {post, {reply, 409, #{}}, #{resend => if_failed_or_conflict}, 4},
            {post, drop,
                #{
                    resend => {if_failed, {~"mode", ~"x", never}},
                    body => fun(_) -> #{~"mode" => ~"x"} end
                },
                1},
            {post, drop,
                #{
                    resend => {if_failed, {~"mode", ~"x", never}},
                    body => fun(_) -> #{~"mode" => ~"y"} end
                },
                4},
            {post, drop, #{resend => {if_failed, {~"mode", ~"x", never}}, body => fun(_) -> [] end},
                4}
        ]
    ].

sends_nothing_again_without_retries_test() ->
    permitio_fixture:run(#{max_retries => 0}, [drop], fun(Client, _) ->
        ?assertMatch({error, #{kind := connection}}, get_user(Client))
    end).

%% The client has no login for it, so the next answer would be the same.
asks_a_proxy_that_wants_a_login_only_once_test() ->
    {Proxy, Url} = permitio_stub:start(),
    ok = permitio_stub:plan(Proxy, fun(_) -> {reply, 407, [], ~""} end),
    Options = #{
        api_url => ~"https://api.example.com",
        api_proxy => Url,
        max_retries => 3,
        max_backoff => 1
    },
    try
        permitio_fixture:run(Options, [], fun(Client, _) ->
            {error, Error} = get_user(Client),
            ?assertMatch(#{kind := connection}, Error),
            ?assertNotEqual(nomatch, string:find(map_get(message, Error), "Use a proxy without")),
            ?assertMatch([#{method := ~"CONNECT"}], permitio_stub:requests(Proxy))
        end)
    after
        permitio_stub:stop(Proxy)
    end.

returns_the_first_good_reply_test() ->
    Plan = [drop, {reply, 503, #{}}, {reply, 200, ~"good"}],
    permitio_fixture:run(#{max_retries => 3, max_backoff => 1}, Plan, fun(Client, _) ->
        ?assertEqual({ok, ~"good"}, get_user(Client))
    end).

%% A failed attempt may have deleted the user.
a_delete_that_finds_nothing_after_a_failed_attempt_is_done_test_() ->
    Gone = {reply, 404, #{error_code => ~"NOT_FOUND"}},
    Body = #{body => fun(_) -> #{~"user" => ~"ann"} end},
    [
        {Title, fun() ->
            Options = #{max_retries => 3, max_backoff => 1},
            permitio_fixture:run(Options, Plan, fun(Client, _) ->
                case {Expected, delete_user(Client, More)} of
                    {done, Result} -> ?assertEqual(ok, Result);
                    {missing, Result} -> ?assertMatch({error, #{kind := not_found}}, Result)
                end
            end)
        end}
     || {Title, Plan, More, Expected} <- [
            {"after a lost reply", [drop, Gone], #{}, done},
            {"after an error of the server", [{reply, 503, #{}}, Gone], #{}, done},
            {"after a refusal", [{reply, 429, #{}}, Gone], #{}, missing},
            {"at once", [Gone], #{}, missing},
            {"with another code", [drop, {reply, 404, #{error_code => ~"NO_ENV"}}], #{}, missing},
            {"with a body", [drop, Gone], Body, missing},
            {"with another method", [drop, Gone], #{method => put}, missing}
        ]
    ].

%% Time

ends_all_attempts_in_one_time_limit_test() ->
    Busy = {reply, 503, [{~"Retry-After", ~"1"}], ~""},
    Options = #{max_retries => 100, timeout => 1300},
    permitio_fixture:run(Options, fun(_) -> Busy end, fun(Client, Stub) ->
        {Ms, Result} = timed(fun() -> get_user(Client) end),
        %% The second wait would end after the time limit, so the last reply is the result.
        ?assertMatch({error, #{kind := server, status := 503}}, Result),
        ?assert(Ms >= 1000 andalso Ms < 2000, Ms),
        ?assertEqual(2, length(permitio_stub:requests(Stub)))
    end).

says_how_long_it_waited_test() ->
    permitio_fixture:run(#{api_timeout => 60}, [{stall, 2000}], fun(Client, _) ->
        {Ms, Result} = timed(fun() -> get_user(Client) end),
        {error, #{kind := timeout, message := Message}} = Result,
        ?assert(Ms >= 60 andalso Ms < 500, Ms),
        ?assertNotEqual(nomatch, string:find(Message, ~" within 60 ms"))
    end).

each_server_has_its_time_limit_test_() ->
    [
        ?_test(
            permitio_fixture:run(
                #{api_timeout => 60, pdp_timeout => 70}, [{stall, 2000}], fun(Client, _) ->
                    {error, #{kind := timeout, message := Message}} = permitio_call:run(Client, #{
                        operation => ~"x", method => get, path => ~"/x", server => Server
                    }),
                    ?assertNotEqual(nomatch, string:find(Message, Within))
                end
            )
        )
     || {Server, Within} <- [{api, ~" within 60 ms"}, {pdp, ~" within 70 ms"}]
    ].

adds_the_wait_of_an_option_test() ->
    Reply = [{stall, 100}, {reply, 200, #{}}],
    permitio_fixture:run(#{timeout => 50}, [Reply], fun(Client, Stub) ->
        ok = permitio_call:run(Client, #{
            operation => ~"x",
            method => get,
            path => ~"/x",
            options => {[{wait, wait}], #{wait => 5000}}
        }),
        ?assertEqual([{~"GET", ~"/x?wait=5", none}], permitio_fixture:sent(Stub))
    end).

%% The VM has a limit for one wait, and these are longer than it.
accepts_very_long_times_test_() ->
    [
        {Title, fun() ->
            Options = #{facts_via_pdp => true, scope => unset, timeout => Timeout},
            permitio_fixture:run(Options, [reply()], fun(Client, _) ->
                View = permitio:wait_for_sync(permitio:with_timeout(Client, Timeout), Wait),
                ?assertMatch({ok, _}, create_user(View))
            end)
        end}
     || {Title, Timeout, Wait} <- [
            {"a big integer", 1 bsl 70, 0},
            {"58 days", 5000000000, 0},
            {"30 days and 30 days", 2592000000, 2592000000}
        ]
    ].

%% Facts through the PDP

sends_facts_through_the_pdp_without_a_scope_test() ->
    permitio_fixture:run(?VIA_PDP, [reply(), reply()], fun(Client, Stub) ->
        {ok, _} = get_user(Client),
        {ok, _} = create_user(Client),
        ?assertEqual(
            [
                {~"GET", ~"/facts/users/ann", none},
                {~"POST", ~"/facts/users", #{~"key" => ~"ann"}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

sends_facts_to_the_url_of_the_pdp_test() ->
    with_stub(tcp, [reply()], fun(Stub, Url) ->
        Options = #{
            api_url => ~"http://127.0.0.1:1", pdp_url => <<Url/binary, "/x">>, facts_via_pdp => true
        },
        with_client(Options, fun(Client) ->
            {ok, _} = get_user(Client),
            ?assertEqual([{~"GET", ~"/x/facts/users/ann", none}], permitio_fixture:sent(Stub))
        end)
    end).

sends_other_calls_to_the_api_test() ->
    Plan = [{reply, 200, ?SCOPE_REPLY}, reply()],
    permitio_fixture:run(?VIA_PDP, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, 5000),
        {ok, _} = get_user(View, #{server => api}),
        ?assertMatch(
            [_, {~"GET", ~"/v2/facts/p/e/users/ann", none}], permitio_fixture:sent(Stub)
        ),
        ?assertEqual([none, none], permitio_fixture:header(Stub, ~"x-wait-timeout"))
    end).

asks_the_pdp_to_wait_test_() ->
    Policy = fun(Wait, Name) -> {[Wait], [Name]} end,
    [
        {lists:flatten(io_lib:format("~tp, ~tp", [Set, OfView])), fun() ->
            Options = maps:merge(?VIA_PDP, #{wait_for_sync => Set}),
            permitio_fixture:run(Options, [reply()], fun(Client, Stub) ->
                View =
                    case OfView of
                        none -> Client;
                        _ -> permitio:wait_for_sync(Client, OfView)
                    end,
                {ok, _} = create_user(View),
                ?assertEqual(Expected, {
                    permitio_fixture:header(Stub, ~"x-wait-timeout"),
                    permitio_fixture:header(Stub, ~"x-timeout-policy")
                })
            end)
        end}
     || {Set, OfView, Expected} <- [
            {unset, none, Policy(none, none)},
            {unset, 5000, Policy(~"5", none)},
            {unset, 0, Policy(~"0", none)},
            {unset, {500, fail}, Policy(~"0.5", ~"fail")},
            {1500, none, Policy(~"1.5", none)},
            {{2000, ignore}, none, Policy(~"2", ~"ignore")},
            {{2000, ignore}, 1000, Policy(~"1", ~"ignore")},
            {{2000, ignore}, {1000, fail}, Policy(~"1", ~"fail")},
            {2000, {1000, fail}, Policy(~"1", ~"fail")}
        ]
    ].

a_call_that_cannot_wait_ignores_the_wait_of_the_client_test() ->
    Options = maps:merge(?VIA_PDP, #{wait_for_sync => {5000, fail}}),
    permitio_fixture:run(Options, [reply()], fun(Client, Stub) ->
        {ok, _} = get_user(Client),
        ?assertEqual([none], permitio_fixture:header(Stub, ~"x-wait-timeout")),
        ?assertEqual([none], permitio_fixture:header(Stub, ~"x-timeout-policy"))
    end).

adds_the_wait_to_the_time_limit_test() ->
    Options = maps:merge(?VIA_PDP, #{timeout => 50}),
    Plan = [[{stall, 100}, reply()], {stall, 2000}],
    permitio_fixture:run(Options, Plan, fun(Client, _) ->
        {ok, _} = create_user(permitio:wait_for_sync(Client, 5000)),
        {error, #{kind := timeout, message := Message}} =
            create_user(permitio:wait_for_sync(Client, 10)),
        ?assertNotEqual(nomatch, string:find(Message, ~" within 60 ms"))
    end).

facts_through_the_pdp_have_the_time_limit_of_the_api_test() ->
    Options = maps:merge(?VIA_PDP, #{api_timeout => 60, pdp_timeout => 2000}),
    permitio_fixture:run(Options, [{stall, 2000}], fun(Client, _) ->
        {error, #{kind := timeout, message := Message}} = get_user(Client),
        ?assertNotEqual(nomatch, string:find(Message, ~"the PDP at ")),
        ?assertNotEqual(nomatch, string:find(Message, ~" within 60 ms"))
    end).

refuses_what_facts_cannot_do_test_() ->
    Wait = fun(Client) -> permitio:wait_for_sync(Client, 5000) end,
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [], fun(Client, Stub) ->
                ?assertEqual(
                    {error, #{
                        kind => invalid_argument,
                        operation => Operation,
                        message => <<Operation/binary, ": ", Text/binary>>
                    }},
                    Call(View(Client))
                ),
                ?assertEqual([], permitio_stub:requests(Stub))
            end)
        end}
     || {Title, Options, View, Call, Operation, Text} <- [
            {"a wait without the PDP", #{}, Wait, fun create_user/1, ~"create_user", <<
                "the client cannot wait for sync, because its facts do not go through the PDP. ",
                "Give start_link the option facts_via_pdp"
            >>},
            {"a wait for a read", ?VIA_PDP, Wait, fun get_user/1, ~"get_user", <<
                "the PDP cannot wait for this call. Make it with the client, and not with the ",
                "view of wait_for_sync"
            >>},
            {"another scope", ?VIA_PDP, fun(Client) -> permitio:with_scope(Client, ~"p", ~"e") end,
                fun get_user/1, ~"get_user", <<
                    "the scope of with_scope cannot be used, because facts go through the PDP, ",
                    "which has one environment"
                >>},
            {"a key that the PDP may read as a path", ?VIA_PDP, fun(Client) -> Client end,
                fun(Client) -> get_user(Client, #{args => #{user_id => ~"a?b"}}) end, ~"get_user",
                <<
                    "user_id has a slash, a control character, one of \\ ? #, an escape such as ",
                    "%2F, or a semicolon at its end"
                >>}
        ]
    ].

says_that_only_the_container_serves_the_call_test_() ->
    Text = ~"Only the PDP container serves this call. The cloud PDP does not",
    [
        ?_test(
            permitio_fixture:run(?VIA_PDP, [{reply, 404, [], ~""}], fun(Client, _) ->
                {error, #{kind := not_found, message := Message}} = Call(Client),
                ?assertNotEqual(nomatch, string:find(Message, Text))
            end)
        )
     || Call <- [
            fun get_user/1,
            fun(Client) ->
                permitio_call:run(Client, #{
                    operation => ~"x",
                    method => get,
                    path => ~"/local/x",
                    server => pdp,
                    container_only => true
                })
            end
        ]
    ].

%% Pages

reads_one_page_test_() ->
    [
        {Title, fun() ->
            permitio_fixture:run([{reply, 200, Json}], fun(Client, Stub) ->
                ?assertEqual({ok, Page}, permitio_call:page(Client, list(Options))),
                ?assertEqual([{~"GET", Target, none}], permitio_fixture:sent(Stub))
            end)
        end}
     || {Title, Options, Json, Page, Target} <- [
            {"with counts", #{}, #{data => [~"a"], total_count => 7, page_count => 1},
                page([~"a"], 7, 1), ~"/v2/facts/p/e/users?page=1"},
            {"with a number and a size", #{role => ~"r", page => 3, per_page => 500},
                #{data => [], total_count => 0}, page([], 0, null),
                ~"/v2/facts/p/e/users?role=r&page=3&per_page=500"},
            {"with counts that are null", #{include_total_count => true},
                #{data => [~"a"], total_count => null, page_count => null},
                page([~"a"], null, null), ~"/v2/facts/p/e/users?include_total_count=true&page=1"},
            {"that is only a list", #{}, [~"a", ~"b"], page([~"a", ~"b"], null, null),
                ~"/v2/facts/p/e/users?page=1"}
        ]
    ].

reads_a_page_without_options_test() ->
    permitio_fixture:run([{reply, 200, [1]}], fun(Client, Stub) ->
        Request = #{
            operation => ~"x", method => get, path => ~"/x", reply => fun(Item) -> {item, Item} end
        },
        ?assertEqual({ok, page([{item, 1}], null, null)}, permitio_call:page(Client, Request)),
        ?assertEqual([{~"GET", ~"/x?page=1", none}], permitio_fixture:sent(Stub))
    end).

refuses_a_wrong_page_test_() ->
    [
        {Title, fun() ->
            permitio_fixture:run([{reply, 200, Json}], fun(Client, _) ->
                {error, #{kind := Kind, message := Message}} =
                    permitio_call:page(Client, list(#{})),
                ?assertEqual(unexpected_response, Kind),
                ?assertNotEqual(nomatch, string:find(Message, Text), Message)
            end)
        end}
     || {Title, Json, Text} <- [
            {"no list", ~"a", ~"the reply is no page of a list"},
            {"without items", #{total_count => 1}, ~"the reply is no page of a list"},
            {"a negative count", #{data => [], total_count => -1}, ~"total_count is no count"},
            {"a count that is text", #{data => [], page_count => ~"1"}, ~"page_count is no count"},
            {"an item of another type", #{data => [~"a", 1]}, ~"data[1]"}
        ]
    ].

reads_all_pages_test_() ->
    [
        {Title, fun() ->
            Plan = [{reply, 200, #{data => [~"a", ~"b"]}}, {reply, 200, [~"c"]}, {reply, 200, []}],
            permitio_fixture:run(Plan, fun(Client, Stub) ->
                Iterator = permitio_call:all(Client, maps:merge(list(Options), More)),
                ?assertEqual([], permitio_stub:requests(Stub)),
                ?assertEqual({ok, [~"a", ~"b", ~"c"]}, permitio_pages:to_list(Iterator)),
                ?assertEqual(
                    [<<"/v2/facts/p/e/users?", Query/binary>> || Query <- Queries],
                    [Target || {~"GET", Target, none} <- permitio_fixture:sent(Stub)]
                )
            end)
        end}
     || {Title, Options, More, Queries} <- [
            {"as large as possible", #{}, #{}, [
                ~"page=1&per_page=100", ~"page=2&per_page=100", ~"page=3&per_page=100"
            ]},
            {"as large as the operation allows", #{}, #{max_per_page => 1000}, [
                ~"page=1&per_page=1000", ~"page=2&per_page=1000", ~"page=3&per_page=1000"
            ]},
            {"with a smaller size and a filter", #{per_page => 2, role => ~"r"}, #{}, [
                ~"role=r&page=1&per_page=2",
                ~"role=r&page=2&per_page=2",
                ~"role=r&page=3&per_page=2"
            ]},
            {"with a size that is too large", #{per_page => 500}, #{}, [
                ~"page=1&per_page=100", ~"page=2&per_page=100", ~"page=3&per_page=100"
            ]},
            {"from another page", #{page => 4}, #{}, [
                ~"page=4&per_page=100", ~"page=5&per_page=100", ~"page=6&per_page=100"
            ]},
            {"with options in functions", #{page => fun() -> 4 end, per_page => fun() -> 2 end},
                #{}, [~"page=4&per_page=2", ~"page=5&per_page=2", ~"page=6&per_page=2"]}
        ]
    ].

refuses_wrong_options_of_all_pages_test_() ->
    [
        ?_test(
            permitio_fixture:run([], fun(Client, _) ->
                Iterator = permitio_call:all(Client, list(Options)),
                {error, #{kind := invalid_argument, message := Message}} =
                    permitio_pages:next(Iterator),
                ?assertEqual(<<"list_users: ", Text/binary>>, Message)
            end)
        )
     || {Options, Text} <- [
            {[], ~"the options must be a map"},
            {#{page => 0}, ~"page must be an integer from 1"},
            {#{per_page => ~"1"}, ~"per_page must be an integer from 1"},
            {#{per_page => null}, ~"per_page is not set. Leave it out"},
            {#{include_total_count => true}, ~"the options have no include_total_count"},
            {#{rol => ~"a"}, ~"the options have no rol"}
        ]
    ].

page(Items, Total, Pages) ->
    #{items => Items, total_count => Total, page_count => Pages}.

list(Options) ->
    #{
        operation => ~"list_users",
        method => get,
        path => ?USERS,
        options => {[{role, text}, {include_total_count, boolean}], Options},
        reply => string
    }.

%% Calls that send nothing

answers_an_empty_question_test_() ->
    Ask = fun(Client, Check) -> permitio_call:nothing(Client, ~"bulk_check", Check) end,
    [
        ?_test(
            permitio_fixture:run([], fun(Client, _) ->
                ?assertEqual({ok, []}, Ask(Client, fun() -> true end)),
                ?assertMatch(
                    {error, #{kind := invalid_argument, message := ~"bulk_check: it is wrong"}},
                    Ask(Client, fun() -> permitio_codec:refuse(~"it", ~"is wrong") end)
                )
            end)
        ),
        ?_assertMatch({error, #{kind := closed}}, Ask(nobody, fun() -> true end)),
        ?_assertMatch({error, #{kind := invalid_argument}}, Ask(~"x", fun() -> true end))
    ].

several_calls_can_have_one_time_limit_test() ->
    Slow = [{stall, 400}, reply()],
    permitio_fixture:run(#{pdp_timeout => 500}, [Slow, {stall, 2000}], fun(Client, _) ->
        Search = #{operation => ~"search", server => pdp},
        {Ms, Result} = timed(fun() ->
            {ok, View} = permitio_call:with_deadline(Client, Search),
            {ok, _} = get_user(View),
            get_user(View)
        end),
        {error, #{kind := timeout, message := Message}} = Result,
        ?assertNotEqual(nomatch, string:find(Message, ~" within 500 ms")),
        ?assert(Ms >= 500 andalso Ms < 850, Ms)
    end),
    ?assertMatch(
        {error, #{kind := closed, operation := ~"search"}},
        permitio_call:with_deadline(nobody, #{operation => ~"search", server => pdp})
    ).

%% Logger

reports_each_attempt_test() ->
    Self = self(),
    Logger = fun(Level, Report) -> Self ! {Level, Report} end,
    Plan = [drop, {reply, 503, #{}}, {reply, 200, #{}}, {raw, ~"no HTTP\r\n\r\n"}, {stall, 2000}],
    Options = #{max_retries => 3, max_backoff => 1, logger => Logger},
    permitio_fixture:run(Options, Plan, fun(Client, _) ->
        {ok, _} = get_user(Client),
        {error, _} = get_user(Client),
        {error, _} = get_user(permitio:with_timeout(Client, 50)),
        Reports = received(),
        ?assertEqual(
            [
                {debug, #{method => ~"GET", route => ?USER, status => Status, attempt => Attempt}}
             || {Status, Attempt} <- [
                    {connection, 1}, {503, 2}, {200, 3}, {unexpected_response, 1}, {timeout, 1}
                ]
            ],
            [{Level, maps:remove(duration_ms, Report)} || {Level, Report} <- Reports]
        ),
        [?assert(is_integer(Ms) andalso Ms >= 0) || {_, #{duration_ms := Ms}} <- Reports],
        {_, #{duration_ms := Last}} = lists:last(Reports),
        ?assert(Last >= 40 andalso Last < 500, Last)
    end).

reports_the_route_through_the_pdp_test() ->
    Self = self(),
    Options = maps:merge(?VIA_PDP, #{logger => fun(_, Report) -> Self ! Report end}),
    permitio_fixture:run(Options, [reply()], fun(Client, _) ->
        {ok, _} = get_user(Client),
        ?assertMatch([#{route := ~"/facts/users/{user_id}"}], received())
    end).

a_crash_of_the_logger_changes_nothing_test_() ->
    [
        ?_test(
            permitio_fixture:run(#{logger => fun(_, _) -> Crash() end}, [reply()], fun(Client, _) ->
                ?assertMatch({ok, _}, get_user(Client))
            end)
        )
     || Crash <- [fun() -> error(x) end, fun() -> exit(x) end, fun() -> throw({failed, x}) end]
    ].

%% Helpers

get_user(Client) ->
    get_user(Client, #{}).

get_user(Client, Changes) ->
    Request = #{
        operation => ~"get_user",
        method => get,
        path => ?USER,
        args => #{user_id => ~"ann"},
        server => facts,
        reply => any
    },
    permitio_call:run(Client, maps:merge(Request, Changes)).

create_user(Client) ->
    permitio_call:run(Client, #{
        operation => ~"create_user",
        method => post,
        path => ?USERS,
        body => fun(_) -> #{~"key" => ~"ann"} end,
        server => facts,
        reply => any,
        waits => true
    }).

delete_user(Client) ->
    delete_user(Client, #{}).

delete_user(Client, Changes) ->
    Request = #{
        operation => ~"delete_user", method => delete, path => ?USER, args => #{user_id => ~"ann"}
    },
    permitio_call:run(Client, maps:merge(Request, Changes)).

reply() ->
    {reply, 200, #{}}.

with_stub(Kind, Plan, Fun) ->
    {Stub, Url} = permitio_stub:start(Kind),
    ok = permitio_stub:plan(Stub, Plan),
    try
        Fun(Stub, Url),
        ?assertEqual([], permitio_stub:planned(Stub))
    after
        ok = permitio_stub:stop(Stub)
    end.

with_client(Options, Fun) ->
    Defaults = #{
        api_key => ?KEY,
        api_url => ~"http://127.0.0.1:1",
        max_retries => 0,
        scope => #{project => ~"p", environment => ~"e"}
    },
    {ok, Client} = permitio:start_link(maps:merge(Defaults, Options)),
    try
        Fun(Client)
    after
        ok = permitio:stop(Client)
    end.

timed(Fun) ->
    timer:tc(Fun, millisecond).

received() ->
    receive
        Message -> [Message | received()]
    after 0 -> []
    end.
