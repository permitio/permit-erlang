-module(openapi_client_tests).

-include_lib("eunit/include/eunit.hrl").

routes_test_() ->
    [
        {atom_to_list(Module) ++ ":" ++ atom_to_list(Name), fun() ->
            check_route(Module, Route)
        end}
     || {Module, Routes} <- openapi_routes:all(),
        {Name, _, _, _, _} = Route <- Routes
    ].

route_inventory_test() ->
    {ok, _} = application:ensure_all_started(openapi),
    {ok, Modules} = application:get_key(openapi, modules),
    Actual = [
        {Module, Name, Arity}
     || Module <- Modules,
        lists:suffix("_api", atom_to_list(Module)),
        {Name, Arity} <- Module:module_info(exports),
        Name =/= module_info
    ],
    Expected = [
        {Module, Name, ArgCount + length(body_args(Body)) + Extra}
     || {Module, Routes} <- openapi_routes:all(),
        {Name, ArgCount, Body, _, _} <- Routes,
        Extra <- [1, 2]
    ],
    ?assertEqual(lists:sort(Expected), lists:sort(Actual)).

body_args(empty) -> [];
body_args(json) -> [#{key => <<"test">>}].

check_route(Module, {Name, ArgCount, Body, Method, Target}) ->
    Ids = [<<"arg", (integer_to_binary(I))/binary>> || I <- lists:seq(1, ArgCount)],
    Call = fun(Host) ->
        with_config(#{host => Host}, fun() ->
            apply(Module, Name, [ctx:background() | Ids] ++ body_args(Body))
        end)
    end,
    {Result, Request} = exchange(200, <<"application/json">>, <<"{}">>, Call),
    ?assertMatch({ok, #{}, #{status := 200}}, Result),
    {Verb, Path, _, Data} = Request,
    ?assertEqual({Method, Target}, {Verb, Path}),
    case Body of
        empty -> ?assertEqual(<<>>, Data);
        json -> ?assertEqual(#{<<"key">> => <<"test">>}, jsx:decode(Data))
    end.

with_config(Config, Call) ->
    Original = application:get_env(openapi, config, #{}),
    ok = application:set_env(openapi, config, Config),
    try
        Call()
    after
        ok = application:set_env(openapi, config, Original)
    end.

optional_only_models_test_() ->
    Models = [
        openapi_action_block_editable,
        openapi_audit_log_objects,
        openapi_condition_set_update,
        openapi_dummy_engine_model,
        openapi_elements_env_type_update,
        openapi_environment_update,
        openapi_http_validation_error,
        openapi_invite_attempt_result,
        openapi_opa_metrics,
        openapi_org_member_update,
        openapi_organization_update,
        openapi_project_update,
        openapi_resource_action_update,
        openapi_resource_attribute_update,
        openapi_resource_instance_update,
        openapi_resource_role_update,
        openapi_resource_update,
        openapi_role_block,
        openapi_role_data,
        openapi_role_update,
        openapi_tenant_update,
        openapi_user_data,
        openapi_user_update,
        openapi_webhook_update
    ],
    [{atom_to_list(Model), ?_assertEqual(#{}, Model:encode(#{}))} || Model <- Models].

array_query_test() ->
    Call = fun(Host) ->
        Params = #{users => [<<"alice">>, <<"bob">>], decision => true, tenant => "other"},
        openapi_audit_logs_api:list_audit_logs(
            ctx:background(), <<"p">>, <<"e">>, #{cfg => #{host => Host}, params => Params}
        )
    end,
    {_, {get, Path, _, _}} = exchange(200, <<"application/json">>, <<"[]">>, Call),
    ?assertEqual(
        <<"/v2/pdps/p/e/audit_logs?users=alice&users=bob&decision=true&tenant=other">>, Path
    ).

async_test() ->
    Call = fun(Host) ->
        openapi_authentication_api:me(ctx:background(), #{
            cfg => #{host => Host},
            hackney_opts => [{async, true}]
        })
    end,
    {{ok, Ref}, _} = exchange(200, <<"application/json">>, <<"[]">>, Call),
    receive
        {hackney_response, Ref, done} -> ok;
        {hackney_response, Ref, {error, Reason}} -> error(Reason)
    after 2000 -> error(async_timeout)
    end.

list_users_test() ->
    Call = fun(Host) ->
        Cfg = #{
            host => <<Host/binary, "/">>,
            auth => #{'HTTPBearer' => <<"fixture">>},
            api_key_prefix => #{<<"Authorization">> => <<"Bearer">>}
        },
        Params = #{
            search => <<"alice & bob">>, page => 1, per_page => 10, ignore => <<"unused">>
        },
        openapi_users_api:list_users(
            ctx:background(), <<"proj">>, <<"env">>, #{cfg => Cfg, params => Params}
        )
    end,
    Json = #{<<"data">> => [#{<<"key">> => <<"alice">>}]},
    {Result, Request} = exchange(
        200, <<"Application/JSON; charset=utf-8">>, jsx:encode(Json), Call
    ),
    ?assertMatch({ok, Json, #{status := 200}}, Result),
    {get, Path, Headers, <<>>} = Request,
    ?assertEqual(<<"/v2/facts/proj/env/users?search=alice+%26+bob&page=1&per_page=10">>, Path),
    ?assertEqual(<<"Bearer fixture">>, maps:get('Authorization', Headers)).

create_user_test() ->
    User = #{key => <<"alice">>, attributes => #{team => <<"ops">>}},
    Call = fun(Host) ->
        openapi_users_api:create_user(
            ctx:background(),
            <<"p">>,
            <<"e">>,
            openapi_user_create:encode(User),
            #{cfg => #{host => Host}}
        )
    end,
    {Result, Request} = exchange(201, <<"application/json">>, jsx:encode(User), Call),
    {post, <<"/v2/facts/p/e/users">>, Headers, Data} = Request,
    ?assertEqual(<<"application/json">>, maps:get('Content-Type', Headers)),
    ?assertNot(maps:is_key('Authorization', Headers)),
    ?assertEqual(jsx:decode(jsx:encode(User)), jsx:decode(Data)),
    ?assertMatch({ok, #{<<"key">> := <<"alice">>}, #{status := 201}}, Result).

encoded_ids_and_app_config_test() ->
    Call = fun(Host) ->
        Config = #{host => Host, auth => #{'HTTPBearer' => <<"Bearer preformatted">>}},
        with_config(Config, fun() ->
            openapi_users_api:get_user(ctx:background(), <<"a/b">>, <<"x y">>, <<"?z#%">>)
        end)
    end,
    {Result, Request} = exchange(
        404, <<"application/problem+json">>, <<"{\"detail\":1}">>, Call
    ),
    {get, Path, Headers, <<>>} = Request,
    ?assertEqual(<<"/v2/facts/a%2Fb/x%20y/users/%3Fz%23%25">>, Path),
    ?assertEqual(<<"Bearer preformatted">>, maps:get('Authorization', Headers)),
    ?assertMatch({error, #{<<"detail">> := 1}, #{status := 404}}, Result).

empty_response_test() ->
    Call = fun(Host) ->
        openapi_users_api:delete_user(
            ctx:background(), <<"p">>, <<"e">>, <<"alice">>, #{cfg => #{host => Host}}
        )
    end,
    {Result, Request} = exchange(204, <<"application/json">>, <<>>, Call),
    ?assertMatch({delete, <<"/v2/facts/p/e/users/alice">>, _, <<>>}, Request),
    ?assertMatch({ok, <<>>, #{status := 204}}, Result).

required_query_test() ->
    Call = fun(Host) ->
        openapi_authentication_api:login_elements(
            ctx:background(), <<"test&value">>, #{cfg => #{host => Host}}
        )
    end,
    {Result, Request} = exchange(403, <<"text/plain">>, <<"denied">>, Call),
    ?assertMatch({get, <<"/v2/auth/login_elements?token=test%26value">>, _, <<>>}, Request),
    ?assertMatch({error, <<"denied">>, #{status := 403}}, Result).

head_request_test() ->
    Call = fun(Host) ->
        openapi_utils:request(
            ctx:background(), head, <<"status">>, [], [], <<>>, [], #{host => Host}
        )
    end,
    {Result, Request} = exchange(200, <<"application/json">>, <<>>, Call),
    ?assertMatch({head, <<"/status">>, _, <<>>}, Request),
    ?assertMatch({ok, <<>>, #{status := 200}}, Result).

malformed_json_test() ->
    {Result, _} = exchange(200, <<"application/json">>, <<"{">>, fun me/1),
    ?assertMatch({error, invalid_json, #{status := 200}}, Result).

untrusted_key_test() ->
    Key = <<"remote_", (integer_to_binary(erlang:unique_integer()))/binary>>,
    Body = jsx:encode(#{Key => 7}),
    {Result, _} = exchange(200, <<"application/json">>, Body, fun me/1),
    ?assertMatch({ok, #{Key := 7}, _}, Result),
    ?assertError(badarg, binary_to_existing_atom(Key, utf8)).

invalid_path_test() ->
    lists:foreach(
        fun(Id) ->
            ?assertEqual(
                {error, invalid_path_segment},
                openapi_users_api:get_user(
                    ctx:background(),
                    <<"p">>,
                    <<"e">>,
                    Id,
                    #{cfg => #{host => <<"http://127.0.0.1:1">>}}
                )
            )
        end,
        [<<>>, <<".">>, <<"..">>]
    ).

transport_failure_test() ->
    {Socket, Host} = listen(),
    ok = gen_tcp:close(Socket),
    ?assertMatch({error, _}, me(Host)).

content_negotiation_test() ->
    ?assertEqual([], openapi_utils:select_header_content_type([])),
    ?assertEqual(
        [{<<"Content-Type">>, <<"text/plain">>}],
        openapi_utils:select_header_content_type([<<"text/plain">>])
    ),
    ?assertEqual(
        [{<<"Content-Type">>, <<"application/json">>}],
        openapi_utils:select_header_content_type([<<"*/*">>])
    ).

optional_fields_test() ->
    ?assertEqual(#{key => <<"a">>}, openapi_user_create:encode(#{key => <<"a">>})),
    ?assertError(function_clause, openapi_user_create:encode(#{})),
    ?assertEqual(#{<<"custom">> => 3}, openapi_attributes:encode(#{<<"custom">> => 3})).

me(Host) ->
    openapi_authentication_api:me(ctx:background(), #{cfg => #{host => Host}}).

listen() ->
    {ok, _} = application:ensure_all_started(openapi),
    {ok, Listen} = gen_tcp:listen(0, [
        binary,
        {packet, http_bin},
        {active, false},
        {ip, {127, 0, 0, 1}}
    ]),
    {ok, Port} = inet:port(Listen),
    {Listen, <<"http://127.0.0.1:", (integer_to_binary(Port))/binary>>}.

exchange(Status, Type, Body, Call) ->
    {Listen, Host} = listen(),
    Parent = self(),
    Server = spawn_link(fun() ->
        {ok, Socket} = gen_tcp:accept(Listen, 3000),
        Request = read_request(Socket),
        ok = gen_tcp:send(Socket, [
            "HTTP/1.1 ",
            integer_to_list(Status),
            " Response\r\n",
            "content-type: ",
            Type,
            "\r\n",
            "Content-Length: ",
            integer_to_list(byte_size(Body)),
            "\r\n",
            "Connection: close\r\n\r\n",
            Body
        ]),
        ok = gen_tcp:close(Socket),
        Parent ! {self(), Request}
    end),
    try
        Result = Call(Host),
        receive
            {Server, Request} -> {Result, Request}
        after 3000 -> error({no_request, Result})
        end
    after
        ok = gen_tcp:close(Listen)
    end.

read_request(Socket) ->
    {ok, {http_request, Method, {abs_path, Path}, _}} = gen_tcp:recv(Socket, 0, 2000),
    Headers = read_headers(Socket, #{}),
    ok = inet:setopts(Socket, [{packet, raw}]),
    Body =
        case maps:get('Content-Length', Headers, <<"0">>) of
            <<"0">> ->
                <<>>;
            Size ->
                {ok, Data} = gen_tcp:recv(Socket, binary_to_integer(Size), 2000),
                Data
        end,
    Verb =
        case Method of
            'GET' -> get;
            'HEAD' -> head;
            'POST' -> post;
            'PUT' -> put;
            'PATCH' -> patch;
            <<"PATCH">> -> patch;
            'DELETE' -> delete
        end,
    {Verb, Path, Headers, Body}.

read_headers(Socket, Headers) ->
    case gen_tcp:recv(Socket, 0, 2000) of
        {ok, http_eoh} -> Headers;
        {ok, {http_header, _, Key, _, Value}} -> read_headers(Socket, Headers#{Key => Value})
    end.
