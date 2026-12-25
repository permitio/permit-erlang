-module(permitio_resource_attributes_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_page_test() ->
    permitio_fixture:run([{reply, 200, [attribute(~"private")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_resource_attributes:list(Client, ~"a|b", #{page => 2, per_page => 5}),
        ?assertMatch(#{items := [#{key := ~"private"}], total_count := null}, Page),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/attributes?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_resource_attributes:list(Client, ~"a|b")),
        Iterator = permitio_resource_attributes:all(Client, ~"a|b"),
        ?assertEqual({ok, []}, permitio_pages:to_list(Iterator)),
        Path = ~"/v2/schema/p/e/resources/a%7Cb/attributes",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=1">>, none},
                {~"GET", <<Path/binary, "?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, [attribute(~"private")]}, {reply, 200, [attribute(~"size")]}, {reply, 200, []}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_attributes:all(Client, ~"a", #{page => 3, per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Attributes} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"private"}, #{key := ~"size"}], Attributes),
        Path = ~"/v2/schema/p/e/resources/a/attributes",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=3&per_page=1">>, none},
                {~"GET", <<Path/binary, "?page=4&per_page=1">>, none},
                {~"GET", <<Path/binary, "?page=5&per_page=1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_keeps_a_type_that_the_sdk_does_not_know_test() ->
    Reply = (attribute(~"c|d"))#{type => ~"geo_point"},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Attribute} = permitio_resource_attributes:get(Client, ~"a|b", ~"c|d"),
        ?assertMatch(#{key := ~"c|d", type := ~"geo_point", built_in := false}, Attribute),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/attributes/c%7Cd", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, attribute(~"private")}], fun(Client, Stub) ->
        {ok, Attribute} = permitio_resource_attributes:create(Client, ~"a|b", #{
            key => ~"private", type => ~"bool", description => ~"Not for everyone"
        }),
        ?assertMatch(#{key := ~"private", type := ~"bool", description := null}, Attribute),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/resources/a%7Cb/attributes", #{
                    ~"key" => ~"private",
                    ~"type" => ~"bool",
                    ~"description" => ~"Not for everyone"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, attribute(~"c|d")}], fun(Client, Stub) ->
        {ok, Attribute} = permitio_resource_attributes:update(Client, ~"a|b", ~"c|d", #{
            type => ~"string", description => null
        }),
        ?assertMatch(#{key := ~"c|d", description := null}, Attribute),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/resources/a%7Cb/attributes/c%7Cd", #{
                    ~"type" => ~"string", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resource_attributes:delete(Client, ~"a|b", ~"c|d")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/resources/a%7Cb/attributes/c%7Cd", none}],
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
            %% The API has no such filter here, unlike in the lists of actions.
            {
                fun(Client) ->
                    permitio_resource_attributes:list(Client, ~"a", #{attributes => #{a => 1}})
                end,
                "list_resource_attributes: the options have no attributes"
            },
            {
                fun(Client) -> permitio_resource_attributes:list(Client, ~"a", #{page => 0}) end,
                "list_resource_attributes: page must be an integer from 1"
            },
            {
                fun(Client) -> permitio_resource_attributes:get(Client, private, ~"b") end,
                "get_resource_attribute: resource_id " ++ Text
            },
            {
                fun(Client) ->
                    permitio_resource_attributes:create(Client, ~"a", #{key => ~"private"})
                end,
                "create_resource_attribute: attribute needs the field type"
            },
            {
                fun(Client) ->
                    permitio_resource_attributes:update(Client, ~"a", ~"b", #{type => bool})
                end,
                "update_resource_attribute: update.type " ++ Text
            },
            {
                fun(Client) -> permitio_resource_attributes:delete(Client, ~"a", ~"b/c") end,
                "delete_resource_attribute: attribute_id has a slash or a control character"
            }
        ]
    ].

%% A reply

attribute(Key) ->
    #{
        key => Key,
        type => ~"bool",
        built_in => false,
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        resource_id => ~"2",
        resource_key => ~"document",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
