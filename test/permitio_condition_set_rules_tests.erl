-module(permitio_condition_set_rules_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filters_and_the_page_test() ->
    permitio_fixture:run([{reply, 200, [rule(~"r")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_condition_set_rules:list(Client, #{
            user_set => ~"a b",
            permission => ~"read",
            resource_set => ~"c&d",
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{user_set := ~"adults"}], total_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/set_rules?user_set=a%20b&permission=read&resource_set=c%26d",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_condition_set_rules:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_condition_set_rules:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/set_rules?page=1", none},
                {~"GET", ~"/v2/facts/p/e/set_rules?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [rule(~"a")]}, {reply, 200, [rule(~"b")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_condition_set_rules:all(Client, #{user_set => ~"adults"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Rules} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Rules),
        Path = ~"/v2/facts/p/e/set_rules?user_set=adults",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

create_returns_every_rule_of_the_reply_test() ->
    permitio_fixture:run([{reply, 200, [rule(~"a"), rule(~"b")]}], fun(Client, Stub) ->
        {ok, Rules} = permitio_condition_set_rules:create(Client, rule()),
        ?assertMatch([#{key := ~"a", resource_set := ~"drafts"}, #{key := ~"b"}], Rules),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/set_rules", #{
                    ~"user_set" => ~"adults",
                    ~"permission" => ~"document:read",
                    ~"resource_set" => ~"drafts"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_names_the_sets_of_a_role_and_a_resource_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        Rule = #{
            user_set => ~"viewer",
            is_role => true,
            permission => ~"document:read",
            resource_set => ~"document",
            is_resource => true
        },
        ?assertEqual(ok, permitio_condition_set_rules:delete(Client, Rule)),
        ?assertEqual(
            [
                {~"DELETE", ~"/v2/facts/p/e/set_rules", #{
                    ~"user_set" => ~"viewer",
                    ~"is_role" => true,
                    ~"permission" => ~"document:read",
                    ~"resource_set" => ~"document",
                    ~"is_resource" => true
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The path is one of the facts, but the PDP does not serve it. So a view that waits for the PDP can
%% call it too, and does not wait.
always_asks_the_api_test() ->
    Scope = #{organization_id => ~"o", project_id => ~"p", environment_id => ~"e"},
    Options = #{facts_via_pdp => true, scope => unset},
    Plan = [{reply, 200, Scope}, {reply, 200, [rule(~"a")]}],
    permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, 5000),
        ?assertMatch({ok, [_]}, permitio_condition_set_rules:create(View, rule())),
        ?assertMatch(
            [{~"GET", ~"/v2/api-key/scope", none}, {~"POST", ~"/v2/facts/p/e/set_rules", _}],
            permitio_fixture:sent(Stub)
        ),
        ?assertEqual([none, none], permitio_fixture:header(Stub, ~"x-wait-timeout"))
    end).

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
            {list(#{userset => ~"a"}), "list_set_permissions: the options have no userset"},
            {
                list(#{~"user_set" => ~"a"}),
                "list_set_permissions: the options need the atom user_set as a key, not a text"
            },
            {
                list(#{resource_set => undefined}),
                "list_set_permissions: resource_set is not set. Leave it out"
            },
            {list(#{permission => read}), "list_set_permissions: permission " ++ Text},
            {
                list(#{user_set => ~""}),
                "list_set_permissions: user_set is blank. Give a value, or leave it out"
            },
            {
                list(#{permission => ~" "}),
                "list_set_permissions: permission is blank. Give a value, or leave it out"
            },
            {
                list(#{resource_set => ~""}),
                "list_set_permissions: resource_set is blank. Give a value, or leave it out"
            },
            {
                create(maps:remove(permission, rule())),
                "assign_set_permissions: rule needs the field permission"
            },
            {
                create((rule())#{user_set => null}),
                "assign_set_permissions: rule.user_set cannot be null here. It needs a value"
            },
            {
                create((rule())#{is_role => ~"true"}),
                "assign_set_permissions: rule.is_role must be true or false"
            },
            {
                delete(maps:remove(resource_set, rule())),
                "unassign_set_permissions: rule needs the field resource_set"
            },
            {
                delete((rule())#{role => ~"viewer"}),
                "unassign_set_permissions: rule has no field role"
            },
            {delete([rule()]), "unassign_set_permissions: rule must be a map"}
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_condition_set_rules:list(Client, Options) end.

create(Rule) ->
    fun(Client) -> permitio_condition_set_rules:create(Client, Rule) end.

delete(Rule) ->
    fun(Client) -> permitio_condition_set_rules:delete(Client, Rule) end.

rule() ->
    #{user_set => ~"adults", permission => ~"document:read", resource_set => ~"drafts"}.

%% Replies

rule(Key) ->
    #{
        key => Key,
        user_set => ~"adults",
        permission => ~"document:read",
        resource_set => ~"drafts",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
