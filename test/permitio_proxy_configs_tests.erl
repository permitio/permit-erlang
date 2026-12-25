-module(permitio_proxy_configs_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(CREDENTIAL, ~"opaque-credential").
-define(USER_AND_PASSWORD, <<"user:", ?CREDENTIAL/binary>>).
%% The API gives this in place of a credential that the API key may not see.
-define(MASK, ~"********").

%% Operations

list_sends_the_page_test() ->
    Plan = [{reply, 200, [config(~"Basic", ?USER_AND_PASSWORD)]}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_proxy_configs:list(Client, #{page => 2, per_page => 5}),
        ?assertNot(shows(?CREDENTIAL, Page)),
        #{items := [#{key := ~"billing", secret := Secret}], total_count := null} = Page,
        ?assertEqual(?USER_AND_PASSWORD, Secret()),
        ?assertEqual(
            [{~"GET", ~"/v2/facts/p/e/proxy_configs?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_proxy_configs:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_proxy_configs:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/proxy_configs?page=1", none},
                {~"GET", ~"/v2/facts/p/e/proxy_configs?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Named = fun(Key) -> {reply, 200, [(config(null, null))#{key := Key}]} end,
    Plan = [Named(~"a"), Named(~"b"), {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_proxy_configs:all(Client, #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        ?assertMatch(
            {ok, [
                #{key := ~"a", secret := null, auth_mechanism := null},
                #{key := ~"b", secret := null, auth_mechanism := null}
            ]},
            permitio_pages:to_list(Iterator)
        ),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/proxy_configs?page=1&per_page=1", none},
                {~"GET", ~"/v2/facts/p/e/proxy_configs?page=2&per_page=1", none},
                {~"GET", ~"/v2/facts/p/e/proxy_configs?page=3&per_page=1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_every_kind_of_credential_test_() ->
    [
        {Mechanism, fun() ->
            permitio_fixture:run([{reply, 200, config(Mechanism, Json)}], fun(Client, Stub) ->
                {ok, Config} = permitio_proxy_configs:get(Client, ~"a|b"),
                ?assertNot(shows(?CREDENTIAL, Config)),
                #{auth_mechanism := Read, secret := Secret} = Config,
                ?assertEqual(Mechanism, Read),
                ?assertEqual(Json, Secret()),
                ?assertMatch(#{secret := Json}, permitio:reveal(Config)),
                ?assertEqual(
                    [{~"GET", ~"/v2/facts/p/e/proxy_configs/a%7Cb", none}],
                    permitio_fixture:sent(Stub)
                )
            end)
        end}
     || {_, Mechanism, Json} <- kinds()
    ].

create_test() ->
    permitio_fixture:run([reply()], fun(Client, Stub) ->
        Rule = #{
            http_method => ~"get",
            url => ~"https://billing.example.com/invoices",
            resource => ~"invoice",
            action => ~"read",
            headers => #{~"X-Region" => ~"eu"}
        },
        {ok, Config} = permitio_proxy_configs:create(Client, (new())#{
            secret => {bearer, ?CREDENTIAL}, mapping_rules => [Rule]
        }),
        ?assertMatch(#{id := ~"1", key := ~"billing"}, Config),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/proxy_configs", #{
                    ~"key" => ~"billing",
                    ~"name" => ~"Billing",
                    ~"auth_mechanism" => ~"Bearer",
                    ~"secret" => ?CREDENTIAL,
                    ~"mapping_rules" => [
                        #{
                            ~"http_method" => ~"get",
                            ~"url" => ~"https://billing.example.com/invoices",
                            ~"resource" => ~"invoice",
                            ~"action" => ~"read",
                            ~"headers" => #{~"X-Region" => ~"eu"}
                        }
                    ]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_test() ->
    permitio_fixture:run([reply()], fun(Client, Stub) ->
        {ok, Config} = permitio_proxy_configs:update(Client, ~"a|b", #{
            name => ~"New",
            mapping_rules => [
                #{http_method => ~"get", url => ~"/x", resource => ~"r", should_delete => true}
            ]
        }),
        ?assertMatch(#{id := ~"1", key := ~"billing"}, Config),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/facts/p/e/proxy_configs/a%7Cb", #{
                    ~"name" => ~"New",
                    ~"mapping_rules" => [
                        #{
                            ~"http_method" => ~"get",
                            ~"url" => ~"/x",
                            ~"resource" => ~"r",
                            ~"should_delete" => true
                        }
                    ]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_proxy_configs:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/facts/p/e/proxy_configs/a%7Cb", none}],
            permitio_fixture:sent(Stub)
        )
    end).

%% The auth mechanism of a credential

a_credential_brings_its_mechanism_test_() ->
    [
        {Mechanism, fun() ->
            permitio_fixture:run([reply(), reply(), reply()], fun(Client, Stub) ->
                Both = #{~"secret" => Json, ~"auth_mechanism" => Mechanism},
                {ok, _} = permitio_proxy_configs:create(Client, (new())#{secret => Secret}),
                {ok, _} = update(Client, #{secret => Secret}),
                {ok, _} = update(Client, #{secret => Secret, auth_mechanism => Mechanism}),
                [{_, _, Created}, {_, _, Updated}, {_, _, Named}] = permitio_fixture:sent(Stub),
                ?assertEqual(Both#{~"key" => ~"billing", ~"name" => ~"Billing"}, Created),
                ?assertEqual(Both, Updated),
                ?assertEqual(Both, Named)
            end)
        end}
     || {Secret, Mechanism, Json} <- kinds()
    ].

refuses_the_mechanism_of_another_credential_test_() ->
    [
        {lists:flatten(io_lib:format("~s and ~s", [Mechanism, Other])), fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                Fields = #{secret => Secret, auth_mechanism => Other},
                Problem =
                    <<"auth_mechanism is not ", Mechanism/binary,
                        ", which the secret needs. Leave it out">>,
                ?assertEqual(
                    <<"create_proxy_config: proxy_config.", Problem/binary>>,
                    refused(permitio_proxy_configs:create(Client, maps:merge(new(), Fields)))
                ),
                ?assertEqual(
                    <<"update_proxy_config: update.", Problem/binary>>,
                    refused(update(Client, Fields))
                ),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Secret, Mechanism, _} <- kinds(),
        Other <- [null, ~"Basic", ~"Bearer", ~"Headers"],
        Other =/= Mechanism
    ].

%% The API can get more of them in a minor release.
sends_a_mechanism_that_this_version_does_not_know_test() ->
    permitio_fixture:run([reply()], fun(Client, Stub) ->
        Secret = {basic, ~"user", ?CREDENTIAL},
        {ok, _} = update(Client, #{secret => Secret, auth_mechanism => ~"Digest"}),
        ?assertEqual(
            [#{~"secret" => ?USER_AND_PASSWORD, ~"auth_mechanism" => ~"Digest"}], bodies(Stub)
        )
    end).

clears_the_credential_test() ->
    permitio_fixture:run([reply()], fun(Client, Stub) ->
        {ok, _} = update(Client, #{secret => null, auth_mechanism => null}),
        ?assertEqual([#{~"secret" => null, ~"auth_mechanism" => null}], bodies(Stub))
    end).

%% The mask stands for a credential of any kind, and a text does not say which kind it is.
an_update_with_what_was_read_keeps_the_mechanism_test_() ->
    [
        {Text, fun() ->
            Plan = [{reply, 200, config(~"Basic", Text)}, reply(), reply()],
            permitio_fixture:run(Plan, fun(Client, Stub) ->
                {ok, #{secret := Secret}} = permitio_proxy_configs:get(Client, ~"billing"),
                {ok, _} = update(Client, #{secret => Secret}),
                {ok, _} = update(Client, #{secret => {bearer, ?MASK}}),
                ?assertEqual(
                    [none, #{~"secret" => Text}, #{~"secret" => ?MASK}], bodies(Stub)
                )
            end)
        end}
     || Text <- [?USER_AND_PASSWORD, ?MASK]
    ].

%% Without an auth mechanism, the API takes any text for a bearer token.
a_create_with_a_text_with_a_colon_needs_the_mechanism_test() ->
    Rule = #{http_method => ~"get", url => ~"/x", resource => ~"r", headers => #{~"A" => ~"b"}},
    Stored = (config(~"Basic", ?USER_AND_PASSWORD))#{mapping_rules => [Rule]},
    permitio_fixture:run([{reply, 200, Stored}, reply()], fun(Client, Stub) ->
        {ok, Read} = permitio_proxy_configs:get(Client, ~"billing"),
        Copy = maps:with([key, name, secret, auth_mechanism, mapping_rules], Read),
        ?assertEqual(
            <<"create_proxy_config: proxy_config.secret has a colon, so it can be a token or a ",
                "user name and a password. Set the auth_mechanism too, or use {bearer, Token} or ",
                "{basic, User, Password}">>,
            refused(permitio_proxy_configs:create(Client, maps:remove(auth_mechanism, Copy)))
        ),
        {ok, _} = permitio_proxy_configs:create(Client, Copy),
        ?assertEqual(
            [
                none,
                #{
                    ~"key" => ~"billing",
                    ~"name" => ~"Billing",
                    ~"secret" => ?USER_AND_PASSWORD,
                    ~"auth_mechanism" => ~"Basic",
                    ~"mapping_rules" => [
                        #{
                            ~"http_method" => ~"get",
                            ~"url" => ~"/x",
                            ~"resource" => ~"r",
                            ~"headers" => #{~"A" => ~"b"}
                        }
                    ]
                }
            ],
            bodies(Stub)
        )
    end).

%% Credentials that a reply repeats

hides_the_credential_in_errors_test_() ->
    [
        {<<Repeated/binary, " at ", Place/binary>>, fun() ->
            Info = #{Repeated => [Repeated]},
            Detail = [#{loc => [~"body", Repeated], msg => Text, type => ~"value_error"}],
            Plan = [
                {reply, 400, #{message => Text, additional_info => Info}},
                {reply, 422, #{detail => Detail}}
            ],
            permitio_fixture:run(Plan ++ Plan, fun(Client, _) ->
                Create = fun() ->
                    permitio_proxy_configs:create(Client, maps:merge(new(), Change))
                end,
                Update = fun() -> update(Client, Change) end,
                [
                    begin
                        {error, Error} = Call(),
                        ?assertNot(shows(Repeated, Error)),
                        ?assertMatch(#{detail := ~"cannot use [REDACTED]"}, Error),
                        ?assertMatch(
                            #{additional_info := #{~"[REDACTED]" := [~"[REDACTED]"]}}, Error
                        ),
                        {error, Invalid} = Call(),
                        ?assertNot(shows(Repeated, Invalid)),
                        ?assertMatch(#{fields := [#{message := ~"cannot use [REDACTED]"}]}, Invalid)
                    end
                 || Call <- [Create, Update]
                ]
            end)
        end}
     || {Place, Change, Repeated} <- repeated(), Text <- [<<"cannot use ", Repeated/binary>>]
    ].

%% Where the credential is, what the caller gives, and what the reply repeats of it.
repeated() ->
    Secret = fun(Given) -> #{secret => Given} end,
    Headers = fun(Value) -> #{~"X-Key" => Value} end,
    [
        {~"a token", Secret({bearer, ?CREDENTIAL}), ?CREDENTIAL},
        {~"a short token", Secret({bearer, ~"pw7"}), ~"pw7"},
        {~"a user and password", Secret({basic, ~"user", ?CREDENTIAL}), ?USER_AND_PASSWORD},
        {~"a password", Secret({basic, ~"user", ?CREDENTIAL}), ?CREDENTIAL},
        {~"a password with a colon", Secret({basic, ~"user", ~"a:b"}), ~"a:b"},
        {~"a short password", Secret({basic, ~"user", ~"pw7"}), ~"pw7"},
        {~"basic auth", Secret({basic, ~"user", ?CREDENTIAL}), base64:encode(?USER_AND_PASSWORD)},
        {~"a header", Secret({headers, Headers(?CREDENTIAL)}), ?CREDENTIAL},
        {~"a map of headers", Secret(Headers(?CREDENTIAL)), ?CREDENTIAL},
        {~"a header with a scheme", Secret({headers, Headers(~"token  pw7")}), ~"pw7"}
        | [
            {~"a header of a rule", (matching(Value))#{secret => null}, Repeated}
         || {Value, Repeated} <- [
                {?CREDENTIAL, ?CREDENTIAL},
                {<<"Bearer ", ?CREDENTIAL/binary>>, ?CREDENTIAL},
                {<<" basic  ", ?CREDENTIAL/binary, " ">>, ?CREDENTIAL},
                {<<"token ", ?CREDENTIAL/binary>>, ?CREDENTIAL},
                {~"Bearer abc1234", ~"Bearer abc1234"},
                {~" Token abc1234 ", ~"Token abc1234"},
                {~"token pw7", ~"token pw7"},
                {~"Basic YTpi", ~"Basic YTpi"}
            ]
        ]
    ].

%% Most headers of a rule are ordinary text, and to replace a `1` would garble other words.
a_short_header_of_a_rule_does_not_garble_an_error_test_() ->
    [
        {<<"'", Value/binary, "'">>, fun() ->
            Detail = ~"field 1 of a rule is true",
            Plan = [{reply, 400, #{message => Detail, id => ~"4f1a-81c1"}}],
            permitio_fixture:run(Plan, fun(Client, _) ->
                {error, Error} = update(Client, matching(Value)),
                ?assertMatch(#{detail := Detail, request_id := ~"4f1a-81c1"}, Error)
            end)
        end}
     || Value <- [
            ~"1", ~"a", ~" ", ~"            ", ~"true", ~"Bearer 1", ~"  Bearer 1  ", ~"1        "
        ]
    ].

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    Tuples = "must be {bearer, Token}, {basic, User, Password} or {headers, Headers}",
    [
        {Message, fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                ?assertEqual(list_to_binary(Message), refused(Call(Client))),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Call, Message} <- [
            {
                fun(Client) -> permitio_proxy_configs:list(Client, #{search => ~"a"}) end,
                "list_proxy_configs: the options have no search"
            },
            {
                fun(Client) -> permitio_proxy_configs:get(Client, ~"a/b") end,
                "get_proxy_config: proxy_config_id has a slash or a control character"
            },
            {
                fun(Client) -> permitio_proxy_configs:delete(Client, ~" ") end,
                "delete_proxy_config: proxy_config_id is blank"
            },
            {
                fun(Client) -> permitio_proxy_configs:create(Client, new()) end,
                "create_proxy_config: proxy_config needs the field secret: a value, or null to "
                "clear it"
            },
            {
                fun(Client) -> permitio_proxy_configs:create(Client, [{secret, null}]) end,
                "create_proxy_config: proxy_config must be a map"
            },
            {
                with_secret({basic, ~"us:er", ?CREDENTIAL}),
                "update_proxy_config: update.secret has a colon in the user name. Basic auth "
                "allows it only in the password"
            },
            {with_secret({bearer, "abc"}), "update_proxy_config: update.secret " ++ Text},
            {with_secret({basic, user, ~"b"}), "update_proxy_config: update.secret " ++ Text},
            {with_secret({basic, ~"a", null}), "update_proxy_config: update.secret " ++ Text},
            {
                with_secret({headers, [{~"a", ~"b"}]}),
                "update_proxy_config: update.secret " ++ Tuples
            },
            {with_secret({token, ?CREDENTIAL}), "update_proxy_config: update.secret " ++ Tuples},
            {with_secret({headers, #{a => 1}}), "update_proxy_config: update.secret " ++ Text},
            {with_secret([?CREDENTIAL]), "update_proxy_config: update.secret " ++ Text},
            {
                with_secret(undefined),
                "update_proxy_config: update.secret is undefined. Leave the field out, or use null "
                "to clear it"
            }
        ]
    ].

with_secret(Secret) ->
    fun(Client) -> update(Client, #{secret => Secret}) end.

refuses_a_secret_without_a_credential_test_() ->
    Blank = "is blank",
    NoValue = "has a header without a value",
    [
        {lists:flatten(io_lib:format("~0tp", [Fields])), fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                Text = iolist_to_binary([
                    "secret ", Problem, ". For no credential, set secret and auth_mechanism to null"
                ]),
                ?assertEqual(
                    <<"create_proxy_config: proxy_config.", Text/binary>>,
                    refused(permitio_proxy_configs:create(Client, maps:merge(new(), Fields)))
                ),
                ?assertEqual(
                    <<"update_proxy_config: update.", Text/binary>>, refused(update(Client, Fields))
                ),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Fields, Problem} <- [
            {#{secret => {bearer, ~""}}, Blank},
            {#{secret => {bearer, ~"  "}}, Blank},
            {#{secret => ~""}, Blank},
            {#{secret => fun() -> ~" " end}, Blank},
            {#{secret => {basic, ~"", ~""}}, Blank},
            {#{secret => {basic, ~" ", ~" "}}, Blank},
            %% As a reply has it.
            {#{secret => ~":", auth_mechanism => ~"Basic"}, Blank},
            {#{secret => {headers, #{}}}, "has no headers"},
            {#{secret => #{}}, "has no headers"},
            {#{secret => {headers, #{~"X-Region" => ~"eu", ~"X-Key" => ~""}}}, NoValue},
            {#{secret => #{~"X-Key" => ~" "}}, NoValue}
        ]
    ].

%% Some services take a key as the user name or as the password alone.
sends_a_user_or_a_password_alone_test() ->
    permitio_fixture:run([reply(), reply(), reply()], fun(Client, Stub) ->
        {ok, _} = permitio_proxy_configs:create(Client, (new())#{
            secret => {basic, ?CREDENTIAL, ~""}
        }),
        {ok, _} = update(Client, #{secret => {basic, ?CREDENTIAL, ~""}}),
        {ok, _} = update(Client, #{secret => {basic, ~"", ?CREDENTIAL}}),
        User = <<?CREDENTIAL/binary, ":">>,
        Password = <<":", ?CREDENTIAL/binary>>,
        ?assertMatch(
            [
                #{~"secret" := User, ~"auth_mechanism" := ~"Basic"},
                #{~"secret" := User, ~"auth_mechanism" := ~"Basic"},
                #{~"secret" := Password, ~"auth_mechanism" := ~"Basic"}
            ],
            bodies(Stub)
        )
    end).

%% Returns the message, which never has the credential.
refused({error, #{kind := invalid_argument, message := Message} = Error}) ->
    ?assertNot(shows(?CREDENTIAL, Error)),
    Message.

%% Helpers

%% Each kind of credential, its mechanism and its JSON. The last one is what a reply has.
kinds() ->
    Headers = #{~"X-Key" => ?CREDENTIAL},
    [
        {{bearer, ?CREDENTIAL}, ~"Bearer", ?CREDENTIAL},
        {{basic, ~"user", ?CREDENTIAL}, ~"Basic", ?USER_AND_PASSWORD},
        {{headers, Headers}, ~"Headers", Headers},
        {Headers, ~"Headers", Headers}
    ].

update(Client, Update) ->
    permitio_proxy_configs:update(Client, ~"billing", Update).

matching(Value) ->
    Rule = #{http_method => ~"get", url => ~"/x", resource => ~"r"},
    #{mapping_rules => [Rule#{headers => #{~"X-Match" => Value}}, Rule]}.

new() ->
    #{key => ~"billing", name => ~"Billing"}.

reply() ->
    {reply, 200, config(~"Bearer", ?CREDENTIAL)}.

config(Mechanism, Secret) ->
    #{
        id => ~"1",
        key => ~"billing",
        name => ~"Billing",
        auth_mechanism => Mechanism,
        secret => Secret,
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05Z",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.

bodies(Stub) ->
    [Body || {_, _, Body} <- permitio_fixture:sent(Stub)].

shows(Text, Term) ->
    Printed = unicode:characters_to_binary(io_lib:format("~0tp", [Term])),
    binary:match(Printed, Text) =/= nomatch.
