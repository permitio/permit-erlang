-module(permitio_resource_roles_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(ROLES, "/v2/schema/p/e/resources/a%7Cb/roles").

%% Roles

list_sends_the_page_test() ->
    permitio_fixture:run([roles([role(~"viewer")])], fun(Client, Stub) ->
        {ok, Page} = permitio_resource_roles:list(Client, ~"a|b", #{page => 2, per_page => 5}),
        ?assertMatch(
            #{items := [#{key := ~"viewer"}], total_count := null, page_count := null}, Page
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/roles?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([roles([]), roles([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_resource_roles:list(Client, ~"a|b")),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_resource_roles:all(Client, ~"a|b"))),
        ?assertEqual(
            [
                {~"GET", <<?ROLES, "?page=1">>, none},
                {~"GET", <<?ROLES, "?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [roles([role(~"a")]), roles([role(~"b")]), roles([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_roles:all(Client, ~"a|b", #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Roles} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Roles),
        ?assertEqual(
            [
                {~"GET", <<?ROLES, "?page=1&per_page=1">>, none},
                {~"GET", <<?ROLES, "?page=2&per_page=1">>, none},
                {~"GET", <<?ROLES, "?page=3&per_page=1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_attributes_test() ->
    Reply = (role(~"c d"))#{attributes => #{city => ~"Oslo"}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{attributes := Attributes, extended_roles := []} = Role} =
            permitio_resource_roles:get(Client, ~"a|b", ~"c d"),
        ?assertEqual(#{~"city" => ~"Oslo"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Role]), "Oslo")),
        ?assertEqual([{~"GET", <<?ROLES, "/c%20d">>, none}], permitio_fixture:sent(Stub))
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, role(~"viewer")}], fun(Client, Stub) ->
        {ok, Role} = permitio_resource_roles:create(Client, ~"a|b", #{
            key => ~"viewer", name => ~"Viewer", permissions => [~"read"]
        }),
        ?assertMatch(#{key := ~"viewer", resource := ~"document"}, Role),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/resources/a%7Cb/roles", #{
                    ~"key" => ~"viewer", ~"name" => ~"Viewer", ~"permissions" => [~"read"]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Only an update keeps the settings of a rule.
update_sends_a_rule_with_its_settings_test() ->
    Settings = #{no_direct_roles_on_object => true},
    Block = #{
        id => ~"4", users_with_role => [(rule_read())#{'when' => Settings}], 'when' => null
    },
    Reply = (role(~"c d"))#{granted_to => Block},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{granted_to := GrantedTo}} = permitio_resource_roles:update(
            Client, ~"a|b", ~"c d", #{
                granted_to => #{users_with_role => [(rule())#{settings => Settings}]},
                description => null
            }
        ),
        ?assertMatch(
            #{users_with_role := [#{role := ~"owner", settings := Settings}], settings := null},
            GrantedTo
        ),
        ?assertEqual(
            [
                {~"PATCH", <<?ROLES, "/c%20d">>, #{
                    ~"granted_to" => #{
                        ~"users_with_role" => [
                            (sent_rule())#{~"when" => #{~"no_direct_roles_on_object" => true}}
                        ]
                    },
                    ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resource_roles:delete(Client, ~"a|b", ~"c d")),
        ?assertEqual([{~"DELETE", <<?ROLES, "/c%20d">>, none}], permitio_fixture:sent(Stub))
    end).

%% Other roles that a role extends, or that extend it

ancestors_and_descendants_test() ->
    Plan = [
        {reply, 200, #{roles => [role(~"viewer")]}},
        {reply, 200, #{roles => [role(~"admin"), role(~"owner")]}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        ?assertMatch(
            {ok, [#{key := ~"viewer"}]},
            permitio_resource_roles:ancestors(Client, ~"a|b", ~"c d")
        ),
        ?assertMatch(
            {ok, [#{key := ~"admin"}, #{key := ~"owner"}]},
            permitio_resource_roles:descendants(Client, ~"a|b", ~"c d")
        ),
        ?assertEqual(
            [
                {~"GET", <<?ROLES, "/c%20d/ancestors">>, none},
                {~"GET", <<?ROLES, "/c%20d/descendants">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Permissions

assign_and_remove_permissions_test() ->
    With = (role(~"c d"))#{permissions => [~"read"]},
    Without = (role(~"c d"))#{permissions => []},
    permitio_fixture:run([{reply, 200, With}, {reply, 200, Without}], fun(Client, Stub) ->
        ?assertMatch(
            {ok, #{permissions := [~"read"]}},
            permitio_resource_roles:assign_permissions(Client, ~"a|b", ~"c d", [~"read"])
        ),
        ?assertMatch(
            {ok, #{permissions := []}},
            permitio_resource_roles:remove_permissions(Client, ~"a|b", ~"c d", [~"read"])
        ),
        Body = #{~"permissions" => [~"read"]},
        ?assertEqual(
            [
                {~"POST", <<?ROLES, "/c%20d/permissions">>, Body},
                {~"DELETE", <<?ROLES, "/c%20d/permissions">>, Body}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Derivations

create_and_delete_a_role_derivation_test() ->
    Plan = [{reply, 200, rule_read()}, {reply, 204, [], ~""}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        ?assertEqual(
            {ok, #{
                role => ~"owner",
                role_id => ~"1",
                on_resource => ~"folder",
                resource_id => ~"2",
                linked_by_relation => ~"parent",
                relation_id => ~"3",
                settings => null
            }},
            permitio_resource_roles:create_role_derivation(Client, ~"a|b", ~"c d", rule())
        ),
        ?assertEqual(
            ok, permitio_resource_roles:delete_role_derivation(Client, ~"a|b", ~"c d", rule())
        ),
        ?assertEqual(
            [
                {~"POST", <<?ROLES, "/c%20d/implicit_grants">>, sent_rule()},
                {~"DELETE", <<?ROLES, "/c%20d/implicit_grants">>, sent_rule()}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The API needs the field, so the SDK sends its default.
update_role_derivation_conditions_test() ->
    Plan = [{reply, 200, #{no_direct_roles_on_object => Value}} || Value <- [true, false]],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Update = fun(Conditions) ->
            permitio_resource_roles:update_role_derivation_conditions(
                Client, ~"a|b", ~"c d", Conditions
            )
        end,
        On = #{no_direct_roles_on_object => true},
        ?assertEqual({ok, On}, Update(On)),
        ?assertEqual({ok, #{no_direct_roles_on_object => false}}, Update(#{})),
        ?assertEqual(
            [
                {~"PUT", <<?ROLES, "/c%20d/implicit_grants/conditions">>, #{
                    ~"no_direct_roles_on_object" => Value
                }}
             || Value <- [true, false]
            ],
            permitio_fixture:sent(Stub)
        )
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
            {
                fun(Client) ->
                    permitio_resource_roles:list(Client, ~"document", #{search => ~"a"})
                end,
                "list_resource_roles: the options have no search"
            },
            {
                fun(Client) ->
                    permitio_pages:next(permitio_resource_roles:all(Client, document))
                end,
                "list_resource_roles: resource_id " ++ Text
            },
            {
                fun(Client) -> permitio_resource_roles:get(Client, ~"document", "viewer") end,
                "get_resource_role: role_id " ++ Text
            },
            {
                fun(Client) ->
                    permitio_resource_roles:create(Client, ~"document", #{name => ~"Viewer"})
                end,
                "create_resource_role: role needs the field key"
            },
            {
                fun(Client) ->
                    permitio_resource_roles:update(Client, ~"document", ~"a", #{key => ~"b"})
                end,
                "update_resource_role: update has no field key"
            },
            {
                fun(Client) ->
                    permitio_resource_roles:assign_permissions(Client, ~"document", ~"a", ~"read")
                end,
                "assign_permissions_to_resource_role: permissions must be a list"
            },
            {
                fun(Client) ->
                    permitio_resource_roles:remove_permissions(Client, ~"document", ~"a", [read])
                end,
                "remove_permissions_from_resource_role: permissions[0] " ++ Text
            },
            {
                fun(Client) ->
                    Rule = maps:remove(on_resource, rule()),
                    permitio_resource_roles:create_role_derivation(
                        Client, ~"document", ~"a", Rule
                    )
                end,
                "create_implicit_grant: rule needs the field on_resource"
            },
            {
                fun(Client) ->
                    Rule = (rule())#{relation => ~"parent"},
                    permitio_resource_roles:delete_role_derivation(
                        Client, ~"document", ~"a", Rule
                    )
                end,
                "delete_implicit_grant: rule has no field relation"
            },
            {
                fun(Client) ->
                    permitio_resource_roles:update_role_derivation_conditions(
                        Client, ~"document", ~"a", #{no_direct_roles_on_object => null}
                    )
                end,
                "update_implicit_grants_conditions: conditions.no_direct_roles_on_object cannot "
                "be null here. Leave the field out"
            }
        ]
    ].

rule() ->
    #{role => ~"owner", on_resource => ~"folder", linked_by_relation => ~"parent"}.

sent_rule() ->
    #{~"role" => ~"owner", ~"on_resource" => ~"folder", ~"linked_by_relation" => ~"parent"}.

%% Replies

rule_read() ->
    (rule())#{role_id => ~"1", resource_id => ~"2", relation_id => ~"3"}.

%% The API sends this list without counts.
roles(Roles) ->
    {reply, 200, Roles}.

role(Key) ->
    #{
        key => Key,
        name => ~"Viewer",
        resource => ~"document",
        resource_id => ~"2",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
