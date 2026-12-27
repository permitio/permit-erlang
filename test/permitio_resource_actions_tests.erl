-module(permitio_resource_actions_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filter_and_the_page_test() ->
    permitio_fixture:run([{reply, 200, [action(~"read")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_resource_actions:list(Client, ~"a|b", #{
            attributes => #{risk => ~"low", audited => true}, page => 2, per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"read"}], total_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/schema/p/e/resources/a%7Cb/actions?attr_audited=true&attr_risk=low",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_resource_actions:list(Client, ~"a|b")),
        Iterator = permitio_resource_actions:all(Client, ~"a|b"),
        ?assertEqual({ok, []}, permitio_pages:to_list(Iterator)),
        Path = ~"/v2/schema/p/e/resources/a%7Cb/actions",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=1">>, none},
                {~"GET", <<Path/binary, "?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [action(~"read")]}, {reply, 200, [action(~"write")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_actions:all(Client, ~"a", #{attributes => #{risk => ~"low"}}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Actions} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"read"}, #{key := ~"write"}], Actions),
        Path = ~"/v2/schema/p/e/resources/a/actions?attr_risk=low",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_attributes_test() ->
    Reply = (action(~"c|d"))#{attributes => #{risk => ~"high"}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Action} = permitio_resource_actions:get(Client, ~"a|b", ~"c|d"),
        #{attributes := Attributes, permission_name := ~"document:c|d"} = Action,
        ?assertEqual(#{~"risk" => ~"high"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Action]), "high")),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/actions/c%7Cd", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, action(~"read")}], fun(Client, Stub) ->
        {ok, Action} = permitio_resource_actions:create(Client, ~"a|b", #{
            key => ~"read", name => ~"Read", attributes => #{risk => ~"low"}
        }),
        ?assertMatch(#{key := ~"read", description := null}, Action),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/resources/a%7Cb/actions", #{
                    ~"key" => ~"read",
                    ~"name" => ~"Read",
                    ~"attributes" => #{~"risk" => ~"low"}
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, action(~"c|d")}], fun(Client, Stub) ->
        {ok, Action} = permitio_resource_actions:update(Client, ~"a|b", ~"c|d", #{
            name => ~"View", attributes => null
        }),
        ?assertMatch(#{key := ~"c|d", attributes := null}, Action),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/resources/a%7Cb/actions/c%7Cd", #{
                    ~"name" => ~"View", ~"attributes" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resource_actions:delete(Client, ~"a|b", ~"c|d")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/resources/a%7Cb/actions/c%7Cd", none}],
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
                    permitio_resource_actions:list(Client, ~"a", #{search => ~"b"})
                end,
                "list_resource_actions: the options have no search"
            },
            {
                fun(Client) ->
                    permitio_resource_actions:list(Client, ~"a", #{attributes => #{risk => null}})
                end,
                "list_resource_actions: attributes has a value that is no text, number or boolean"
            },
            {
                fun(Client) -> permitio_resource_actions:list(Client, read) end,
                "list_resource_actions: resource_id " ++ Text
            },
            {
                fun(Client) -> permitio_resource_actions:get(Client, ~"a", undefined) end,
                "get_resource_action: action_id " ++ Text
            },
            {
                fun(Client) ->
                    permitio_resource_actions:create(Client, ~"a", #{key => ~"read"})
                end,
                "create_resource_action: action needs the field name"
            },
            {
                fun(Client) ->
                    permitio_resource_actions:update(Client, ~"a", ~"read", #{key => ~"view"})
                end,
                "update_resource_action: update has no field key"
            },
            {
                fun(Client) ->
                    permitio_resource_actions:update(Client, ~"a", ~"read", #{name => null})
                end,
                "update_resource_action: update.name cannot be null here. Leave the field out"
            },
            {
                fun(Client) -> permitio_resource_actions:delete(Client, ~"a", ~"b/c") end,
                "delete_resource_action: action_id has a slash or a control character"
            }
        ]
    ].

%% A reply

action(Key) ->
    #{
        key => Key,
        name => ~"Read",
        permission_name => <<"document:", Key/binary>>,
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        resource_id => ~"2",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
