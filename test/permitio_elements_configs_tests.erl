-module(permitio_elements_configs_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_page_test() ->
    Reply = #{data => [config(~"a b")], total_count => 7, page_count => 2},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Page} = permitio_elements_configs:list(Client, #{page => 2, per_page => 5}),
        ?assertMatch(#{items := [#{key := ~"a b"}], total_count := 7, page_count := 2}, Page),
        ?assertEqual(
            [{~"GET", ~"/v2/elements/p/e/config?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_elements_configs:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_elements_configs:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/elements/p/e/config?page=1", none},
                {~"GET", ~"/v2/elements/p/e/config?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [config(~"a")]}, {reply, 200, [config(~"b")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_elements_configs:all(Client, #{page => 3}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Configs} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Configs),
        ?assertEqual(
            [
                {~"GET", ~"/v2/elements/p/e/config?page=3&per_page=100", none},
                {~"GET", ~"/v2/elements/p/e/config?page=4&per_page=100", none},
                {~"GET", ~"/v2/elements/p/e/config?page=5&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_settings_and_the_url_of_the_webhook_test() ->
    Webhook = (common())#{type => ~"elements", url => ~"https://hook.example/path"},
    Reply = (config(~"a b"))#{settings => #{theme => ~"dark"}, webhook => Webhook},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Config} = permitio_elements_configs:get(Client, ~"a b"),
        #{key := ~"a b", settings := Settings, webhook := #{url := Url}} = Config,
        ?assertEqual(#{~"theme" => ~"dark"}, Settings()),
        ?assertEqual(~"https://hook.example/path", Url()),
        Printed = io_lib:format("~tp", [Config]),
        ?assertEqual(nomatch, re:run(Printed, "dark|hook\\.example")),
        ?assertEqual(
            [{~"GET", ~"/v2/elements/p/e/config/a%20b", none}], permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, config(~"members")}], fun(Client, Stub) ->
        {ok, Config} = permitio_elements_configs:create(Client, #{
            key => ~"members",
            name => ~"Members",
            elements_type => ~"user_management",
            settings => #{theme => ~"dark"},
            roles_to_levels => #{'LEVEL_1' => [~"admin"], ~"HIDDEN" => []},
            webhook => #{url => ~"https://hook", bearer_token => fun() -> ~"hook-token" end}
        }),
        ?assertMatch(#{key := ~"members", webhook := null, email_notifications := false}, Config),
        ?assertEqual(
            [
                {~"POST", ~"/v2/elements/p/e/config", #{
                    ~"key" => ~"members",
                    ~"name" => ~"Members",
                    ~"elements_type" => ~"user_management",
                    ~"settings" => #{~"theme" => ~"dark"},
                    ~"roles_to_levels" => #{~"LEVEL_1" => [~"admin"], ~"HIDDEN" => []},
                    ~"webhook" => #{~"url" => ~"https://hook", ~"bearer_token" => ~"hook-token"}
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_sends_only_what_is_named_test() ->
    permitio_fixture:run([{reply, 200, config(~"a b")}], fun(Client, Stub) ->
        {ok, Config} = permitio_elements_configs:update(Client, ~"a b", #{
            name => ~"New", roles_to_levels => #{}, webhook => #{url => ~"https://hook"}
        }),
        ?assertMatch(#{key := ~"a b"}, Config),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/elements/p/e/config/a%20b", #{
                    ~"name" => ~"New",
                    ~"roles_to_levels" => #{},
                    ~"webhook" => #{~"url" => ~"https://hook"}
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The path of this operation has no `config`.
delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_elements_configs:delete(Client, ~"a b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/elements/p/e/a%20b", none}], permitio_fixture:sent(Stub)
        )
    end).

%% The URL of a webhook can hold a credential too.
hides_the_webhook_that_an_error_repeats_test_() ->
    Url = ~"https://hook.example/canary-path",
    Create = fun(Client, Webhook) ->
        permitio_elements_configs:create(Client, (new())#{webhook => Webhook})
    end,
    Update = fun(Client, Webhook) ->
        permitio_elements_configs:update(Client, ~"a", #{
            roles_to_levels => #{}, webhook => Webhook
        })
    end,
    [
        {Title, fun() ->
            Reply = #{message => Sent, additional_info => #{input => Sent}},
            permitio_fixture:run([{reply, 400, Reply}], fun(Client, _) ->
                {error, Error} = Call(Client, #{url => Url, bearer_token => Token}),
                ?assertMatch(
                    #{detail := Shown, additional_info := #{~"input" := Shown}}, Error
                ),
                ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Error]), "canary|pw7"))
            end)
        end}
     || {Title, Call, Token, Sent, Shown} <- [
            {"create", Create, ~"canary-token", <<"cannot send canary-token to ", Url/binary>>,
                ~"cannot send [REDACTED] to [REDACTED]"},
            {"update", Update, ~"canary-token", <<"cannot send canary-token to ", Url/binary>>,
                ~"cannot send [REDACTED] to [REDACTED]"},
            {"a short token", Update, ~"pw7", ~"cannot use pw7", ~"cannot use [REDACTED]"},
            {"a token without its scheme", Update, ~"Bearer pw7", ~"cannot use pw7",
                ~"cannot use [REDACTED]"},
            {"a blank token", Update, ~" ", ~"cannot use it", ~"cannot use it"}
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
                fun(Client) -> permitio_elements_configs:list(Client, #{search => ~"a"}) end,
                "list_elements_configs: the options have no search"
            },
            {
                fun(Client) -> permitio_elements_configs:get(Client, members) end,
                "get_elements_config: elements_config_id " ++ Text
            },
            {
                fun(Client) -> permitio_elements_configs:delete(Client, ~"..") end,
                "delete_elements_config: elements_config_id has a part that is . or .."
            },
            {
                create(maps:remove(settings, new())),
                "create_elements_config: config needs the field settings"
            },
            {
                create((new())#{elements_type := user_management}),
                "create_elements_config: config.elements_type " ++ Text
            },
            {
                create((new())#{roles_to_levels := #{~"LEVEL_1" => ~"admin"}}),
                "create_elements_config: config.roles_to_levels must be a list"
            },
            {
                create((new())#{webhook => #{url => ~"https://hook", token => ~"a"}}),
                "create_elements_config: config.webhook has no field token"
            },
            {
                fun(Client) -> permitio_elements_configs:update(Client, ~"a", #{}) end,
                "update_elements_config: update needs the field roles_to_levels"
            },
            {
                fun(Client) ->
                    permitio_elements_configs:update(Client, ~"a", #{
                        roles_to_levels => #{}, webhook => null
                    })
                end,
                "update_elements_config: update.webhook cannot be null here. Leave the field out"
            }
        ]
    ].

create(Config) ->
    fun(Client) -> permitio_elements_configs:create(Client, Config) end.

new() ->
    #{
        key => ~"members",
        name => ~"Members",
        elements_type => ~"user_management",
        settings => #{},
        roles_to_levels => #{}
    }.

%% Replies

config(Key) ->
    (common())#{
        key => Key,
        name => ~"Members",
        elements_type => ~"user_management",
        is_active => true,
        settings => #{},
        roles_to_levels => #{}
    }.

common() ->
    #{
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05Z",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
