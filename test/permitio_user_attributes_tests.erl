-module(permitio_user_attributes_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_page_test() ->
    permitio_fixture:run([{reply, 200, [attribute(~"age")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_user_attributes:list(Client, #{page => 2, per_page => 5}),
        ?assertMatch(#{items := [#{key := ~"age", type := ~"number"}], total_count := null}, Page),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/users/attributes?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_user_attributes:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_user_attributes:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/users/attributes?page=1", none},
                {~"GET", ~"/v2/schema/p/e/users/attributes?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Pages = [[attribute(~"age")], [attribute(~"city")], []],
    permitio_fixture:run([{reply, 200, Page} || Page <- Pages], fun(Client, Stub) ->
        Iterator = permitio_user_attributes:all(Client, #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Attributes} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"age"}, #{key := ~"city"}], Attributes),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/users/attributes?page=1&per_page=1", none},
                {~"GET", ~"/v2/schema/p/e/users/attributes?page=2&per_page=1", none},
                {~"GET", ~"/v2/schema/p/e/users/attributes?page=3&per_page=1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_test() ->
    permitio_fixture:run([{reply, 200, attribute(~"a b")}], fun(Client, Stub) ->
        {ok, Attribute} = permitio_user_attributes:get(Client, ~"a b"),
        ?assertMatch(
            #{key := ~"a b", resource_key := ~"__user", built_in := false, description := null},
            Attribute
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/users/attributes/a%20b", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, attribute(~"age")}], fun(Client, Stub) ->
        {ok, Attribute} = permitio_user_attributes:create(Client, #{
            key => ~"age", type => ~"number", description => ~"In years"
        }),
        ?assertMatch(#{key := ~"age", type := ~"number"}, Attribute),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/users/attributes", #{
                    ~"key" => ~"age", ~"type" => ~"number", ~"description" => ~"In years"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_the_description_test() ->
    permitio_fixture:run([{reply, 200, attribute(~"a b")}], fun(Client, Stub) ->
        {ok, Attribute} = permitio_user_attributes:update(Client, ~"a b", #{
            type => ~"number", description => null
        }),
        ?assertMatch(#{key := ~"a b", description := null}, Attribute),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/users/attributes/a%20b", #{
                    ~"type" => ~"number", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_user_attributes:delete(Client, ~"a b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/users/attributes/a%20b", none}],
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
                fun(Client) -> permitio_user_attributes:list(Client, #{key => ~"age"}) end,
                "list_user_attributes: the options have no key"
            },
            {
                fun(Client) -> permitio_user_attributes:list(Client, #{per_page => 0}) end,
                "list_user_attributes: per_page must be an integer from 1"
            },
            {
                fun(Client) -> permitio_user_attributes:get(Client, age) end,
                "get_user_attribute: attribute_id " ++ Text
            },
            {
                fun(Client) -> permitio_user_attributes:delete(Client, ~"a/b") end,
                "delete_user_attribute: attribute_id has a slash or a control character"
            },
            {
                fun(Client) -> permitio_user_attributes:create(Client, #{key => ~"age"}) end,
                "create_user_attribute: attribute needs the field type"
            },
            {
                fun(Client) ->
                    permitio_user_attributes:create(Client, #{key => ~"age", type => number})
                end,
                "create_user_attribute: attribute.type " ++ Text
            },
            {
                fun(Client) ->
                    permitio_user_attributes:update(Client, ~"age", #{key => ~"years"})
                end,
                "update_user_attribute: update has no field key"
            },
            {
                fun(Client) -> permitio_user_attributes:update(Client, ~"age", #{type => null}) end,
                "update_user_attribute: update.type cannot be null here. Leave the field out"
            }
        ]
    ].

%% Replies

attribute(Key) ->
    #{
        key => Key,
        type => ~"number",
        built_in => false,
        resource_id => ~"2",
        resource_key => ~"__user",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
