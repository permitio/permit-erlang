-module(permitio_resource_action_groups_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filter_and_the_page_test() ->
    permitio_fixture:run([{reply, 200, [group(~"editing")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_resource_action_groups:list(Client, ~"a|b", #{
            attributes => #{risk => ~"low", level => 1.5}, page => 2, per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"editing"}], total_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/schema/p/e/resources/a%7Cb/action_groups?attr_level=1.5&attr_risk=low",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_resource_action_groups:list(Client, ~"a|b")),
        Iterator = permitio_resource_action_groups:all(Client, ~"a|b"),
        ?assertEqual({ok, []}, permitio_pages:to_list(Iterator)),
        Path = ~"/v2/schema/p/e/resources/a%7Cb/action_groups",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=1">>, none},
                {~"GET", <<Path/binary, "?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [group(~"editing")]}, {reply, 200, [group(~"all")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_action_groups:all(Client, ~"a", #{
            attributes => #{risk => ~"low"}
        }),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Groups} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"editing"}, #{key := ~"all"}], Groups),
        Path = ~"/v2/schema/p/e/resources/a/action_groups?attr_risk=low",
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
    Reply = (group(~"c|d"))#{actions => [~"read"], attributes => #{risk => ~"high"}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Group} = permitio_resource_action_groups:get(Client, ~"a|b", ~"c|d"),
        #{attributes := Attributes, actions := [~"read"]} = Group,
        ?assertEqual(#{~"risk" => ~"high"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Group]), "high")),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/action_groups/c%7Cd", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, group(~"editing")}], fun(Client, Stub) ->
        {ok, Group} = permitio_resource_action_groups:create(Client, ~"a|b", #{
            key => ~"editing", name => ~"Editing", actions => [~"read", ~"write"]
        }),
        ?assertMatch(#{key := ~"editing", actions := []}, Group),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/resources/a%7Cb/action_groups", #{
                    ~"key" => ~"editing",
                    ~"name" => ~"Editing",
                    ~"actions" => [~"read", ~"write"]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% An empty list takes all actions out of the group, so it must not be left out.
update_sends_an_empty_list_test() ->
    permitio_fixture:run([{reply, 200, group(~"c|d")}], fun(Client, Stub) ->
        {ok, Group} = permitio_resource_action_groups:update(Client, ~"a|b", ~"c|d", #{
            actions => [], description => null
        }),
        ?assertMatch(#{key := ~"c|d", description := null}, Group),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/resources/a%7Cb/action_groups/c%7Cd", #{
                    ~"actions" => [], ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resource_action_groups:delete(Client, ~"a|b", ~"c|d")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/resources/a%7Cb/action_groups/c%7Cd", none}],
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
                    permitio_resource_action_groups:list(Client, ~"a", #{actions => ~"read"})
                end,
                "list_resource_action_groups: the options have no actions"
            },
            {
                fun(Client) ->
                    permitio_resource_action_groups:list(Client, ~"a", #{attributes => null})
                end,
                "list_resource_action_groups: attributes is not set. Leave it out"
            },
            {
                fun(Client) -> permitio_resource_action_groups:get(Client, ~"a", "editing") end,
                "get_resource_action_group: action_group_id " ++ Text
            },
            {
                create(#{key => ~"editing"}),
                "create_resource_action_group: action_group needs the field name"
            },
            {
                create(#{key => ~"editing", name => ~"Editing", actions => [read]}),
                "create_resource_action_group: action_group.actions[0] " ++ Text
            },
            {
                fun(Client) ->
                    permitio_resource_action_groups:update(Client, ~"a", ~"b", #{actions => null})
                end,
                "update_resource_action_group: update.actions cannot be null here. "
                "Leave the field out"
            },
            {
                fun(Client) -> permitio_resource_action_groups:delete(Client, ~"a", ~"b/c") end,
                "delete_resource_action_group: action_group_id has a slash or a control character"
            }
        ]
    ].

create(Group) ->
    fun(Client) -> permitio_resource_action_groups:create(Client, ~"a", Group) end.

%% A reply

group(Key) ->
    #{
        key => Key,
        name => ~"Editing",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        resource_id => ~"2",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
