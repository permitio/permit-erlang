-module(permitio_roles_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

%% Roles

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [role(~"a|b")], total_count => 7, page_count => 4}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_roles:list(Client, #{
            search => ~"a&b",
            attributes => #{~"tier name" => ~"gold", seats => 10, paid => true},
            include_total_count => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"a|b"}], total_count := 7, page_count := 4}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/schema/p/e/roles?attr_paid=true&attr_seats=10&attr_tier%20name=gold",
                        "&include_total_count=true&search=a%26b&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([roles([]), roles([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := [], total_count := null}}, permitio_roles:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_roles:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/roles?page=1", none},
                {~"GET", ~"/v2/schema/p/e/roles?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [roles([role(~"a")]), roles([role(~"b")]), roles([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_roles:all(Client, #{search => ~"ed"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Roles} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Roles),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/roles?search=ed&page=1&per_page=100", none},
                {~"GET", ~"/v2/schema/p/e/roles?search=ed&page=2&per_page=100", none},
                {~"GET", ~"/v2/schema/p/e/roles?search=ed&page=3&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_attributes_test() ->
    Reply = (role(~"a|b"))#{attributes => #{city => ~"Oslo"}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{attributes := Attributes, description := null} = Role} =
            permitio_roles:get(Client, ~"a|b"),
        ?assertEqual(#{~"city" => ~"Oslo"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Role]), "Oslo")),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/roles/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, role(~"editor")}], fun(Client, Stub) ->
        {ok, Role} = permitio_roles:create(Client, #{
            key => ~"editor",
            name => ~"Editor",
            permissions => [~"document:read"],
            extended_roles => [~"viewer"]
        }),
        ?assertMatch(#{key := ~"editor", name := ~"Editor"}, Role),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/roles", #{
                    ~"key" => ~"editor",
                    ~"name" => ~"Editor",
                    ~"permissions" => [~"document:read"],
                    ~"extends" => [~"viewer"]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, role(~"a|b")}], fun(Client, Stub) ->
        {ok, Role} = permitio_roles:update(Client, ~"a|b", #{
            name => ~"Editor", description => null
        }),
        ?assertMatch(#{key := ~"a|b", description := null}, Role),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/roles/a%7Cb", #{
                    ~"name" => ~"Editor", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_roles:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/roles/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

%% Other roles that a role extends, or that extend it

ancestors_and_descendants_test() ->
    Plan = [
        {reply, 200, #{roles => [role(~"viewer")]}},
        {reply, 200, #{roles => [role(~"admin"), role(~"owner")]}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        ?assertMatch({ok, [#{key := ~"viewer"}]}, permitio_roles:ancestors(Client, ~"a|b")),
        ?assertMatch(
            {ok, [#{key := ~"admin"}, #{key := ~"owner"}]},
            permitio_roles:descendants(Client, ~"a|b")
        ),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/roles/a%7Cb/ancestors", none},
                {~"GET", ~"/v2/schema/p/e/roles/a%7Cb/descendants", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Permissions

assign_and_remove_permissions_test() ->
    With = (role(~"a|b"))#{permissions => [~"document:read"]},
    Without = (role(~"a|b"))#{permissions => []},
    permitio_fixture:run([{reply, 200, With}, {reply, 200, Without}], fun(Client, Stub) ->
        Permissions = [~"document:read"],
        ?assertMatch(
            {ok, #{permissions := Permissions}},
            permitio_roles:assign_permissions(Client, ~"a|b", Permissions)
        ),
        ?assertMatch(
            {ok, #{permissions := []}},
            permitio_roles:remove_permissions(Client, ~"a|b", Permissions)
        ),
        Body = #{~"permissions" => Permissions},
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/roles/a%7Cb/permissions", Body},
                {~"DELETE", ~"/v2/schema/p/e/roles/a%7Cb/permissions", Body}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Several roles

bulk_replace_tells_which_roles_are_new_test() ->
    Reply = #{created => [~"document#editor"], updated => [~"admin"]},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        ?assertEqual(
            {ok, #{created => [~"document#editor"], updated => [~"admin"]}},
            permitio_roles:bulk_replace(Client, [
                #{key => ~"editor", name => ~"Editor", resource => ~"document"},
                #{key => ~"admin", name => ~"Admin"}
            ])
        ),
        ?assertEqual(
            [
                {~"PUT", ~"/v2/schema/p/e/bulk/roles", #{
                    ~"operations" => [
                        #{~"key" => ~"editor", ~"name" => ~"Editor", ~"resource" => ~"document"},
                        #{~"key" => ~"admin", ~"name" => ~"Admin"}
                    ]
                }}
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
            {list(#{title => ~"a"}), "list_roles: the options have no title"},
            {list(#{search => undefined}), "list_roles: search is not set. Leave it out"},
            {
                list(#{attributes => #{}}),
                "list_roles: attributes must be a map with at least one attribute"
            },
            {
                list(#{attributes => #{tier => [~"gold"]}}),
                "list_roles: attributes has a value that is no text, number or boolean"
            },
            {
                list(#{include_total_count => ~"true"}),
                "list_roles: include_total_count must be true or false"
            },
            {
                %% An iterator does not need the count, and the API marks it as deprecated.
                fun(Client) ->
                    permitio_pages:next(permitio_roles:all(Client, #{include_total_count => true}))
                end,
                "list_roles: the options have no include_total_count"
            },
            {fun(Client) -> permitio_roles:get(Client, "editor") end, "get_role: role_id " ++ Text},
            {
                fun(Client) -> permitio_roles:create(Client, #{key => ~"a"}) end,
                "create_role: role needs the field name"
            },
            {
                fun(Client) ->
                    permitio_roles:create(Client, #{
                        key => ~"a", name => ~"A", extends => [~"viewer"]
                    })
                end,
                "create_role: role has no field extends"
            },
            {
                fun(Client) -> permitio_roles:update(Client, ~"a", #{name => null}) end,
                "update_role: update.name cannot be null here. Leave the field out"
            },
            {
                fun(Client) ->
                    permitio_roles:update(Client, ~"a", #{
                        granted_to => #{users_with_role => [#{role => ~"owner"}]}
                    })
                end,
                "update_role: update.granted_to.users_with_role[0] needs the field "
                "linked_by_relation"
            },
            {
                fun(Client) -> permitio_roles:assign_permissions(Client, ~"a", ~"doc:read") end,
                "assign_permissions_to_role: permissions must be a list"
            },
            {
                fun(Client) -> permitio_roles:remove_permissions(Client, ~"a", [read]) end,
                "remove_permissions_from_role: permissions[0] " ++ Text
            },
            {
                fun(Client) ->
                    permitio_roles:bulk_replace(Client, [
                        #{key => ~"a", name => ~"A"}, #{key => ~"b"}
                    ])
                end,
                "bulk_create_or_replace_roles: roles[1] needs the field name"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_roles:list(Client, Options) end.

%% Replies

%% The API sends the list without counts, unless the call asks for them.
roles(Roles) ->
    {reply, 200, Roles}.

role(Key) ->
    #{
        key => Key,
        name => ~"Editor",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
