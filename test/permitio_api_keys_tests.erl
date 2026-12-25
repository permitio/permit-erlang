-module(permitio_api_keys_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(SECRET, ~"opaque-secret-of-the-key").

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [api_key()], total_count => 7, page_count => 4}}],
    run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_api_keys:list(Client, #{
            object_type => ~"env", proj_id => ~"a b", page => 2, per_page => 1
        }),
        ?assertMatch(
            #{items := [#{id := ~"k1", secret := null}], total_count := 7, page_count := 4}, Page
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/api-key?object_type=env&proj_id=a%20b&page=2&per_page=1", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Empty = {reply, 200, #{data => []}},
    run([Empty, Empty], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_api_keys:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_api_keys:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/api-key?page=1", none},
                {~"GET", ~"/v2/api-key?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, #{data => [api_key()]}},
        {reply, 200, #{data => [(api_key())#{id => ~"k2"}]}},
        {reply, 200, #{data => []}}
    ],
    run(Plan, fun(Client, Stub) ->
        Iterator = permitio_api_keys:all(Client, #{proj_id => ~"p1"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Keys} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{id := ~"k1"}, #{id := ~"k2"}], Keys),
        ?assertEqual(
            [
                {~"GET", ~"/v2/api-key?proj_id=p1&page=1&per_page=100", none},
                {~"GET", ~"/v2/api-key?proj_id=p1&page=2&per_page=100", none},
                {~"GET", ~"/v2/api-key?proj_id=p1&page=3&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The project and the environment are arguments, not the scope of the client.
returns_a_key_with_its_hidden_secret_test_() ->
    New = #{organization_id => ~"o", object_type => ~"org", access_level => ~"read"},
    Sent = #{~"organization_id" => ~"o", ~"object_type" => ~"org", ~"access_level" => ~"read"},
    [
        {Title, fun() ->
            run([{reply, 200, (api_key())#{secret => ?SECRET}}], fun(Client, Stub) ->
                {ok, #{id := ~"k1", secret := Secret} = Key} = Call(Client),
                ?assertEqual(?SECRET, Secret()),
                ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Key]), ?SECRET)),
                ?assertEqual([Request], permitio_fixture:sent(Stub))
            end)
        end}
     || {Title, Call, Request} <- [
            {"get", fun(Client) -> permitio_api_keys:get(Client, ~"a b") end, {
                ~"GET", ~"/v2/api-key/a%20b", none
            }},
            {"get_environment_key",
                fun(Client) ->
                    permitio_api_keys:get_environment_key(Client, ~"my shop", ~"my dev")
                end,
                {~"GET", ~"/v2/api-key/my%20shop/my%20dev", none}},
            {"create", fun(Client) -> permitio_api_keys:create(Client, New) end, {
                ~"POST", ~"/v2/api-key", Sent
            }},
            {"rotate_secret", fun(Client) -> permitio_api_keys:rotate_secret(Client, ~"a b") end, {
                ~"POST", ~"/v2/api-key/a%20b/rotate-secret", none
            }}
        ]
    ].

delete_test() ->
    run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_api_keys:delete(Client, ~"a b")),
        ?assertEqual([{~"DELETE", ~"/v2/api-key/a%20b", none}], permitio_fixture:sent(Stub))
    end).

%% Each rotation revokes the secret of the one before.
rotates_a_secret_only_once_test_() ->
    Options = #{scope => unset, max_retries => 3, max_backoff => 0},
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [Step], fun(Client, Stub) ->
                ?assertMatch(
                    {error, #{kind := Kind}}, permitio_api_keys:rotate_secret(Client, ~"k1")
                ),
                ?assertMatch([_], permitio_fixture:sent(Stub))
            end)
        end}
     || {Title, Step, Kind} <- [
            {"too many requests", {reply, 429, #{}}, rate_limited},
            {"the server failed", {reply, 503, #{}}, server},
            {"no reply", drop, connection}
        ]
    ].

%% The type of `id` is wrong, and the reply has the new secret.
an_error_does_not_show_the_secret_of_the_reply_test() ->
    run([{reply, 200, (api_key())#{id => 1, secret => ?SECRET}}], fun(Client, _) ->
        {error, Error} = permitio_api_keys:rotate_secret(Client, ~"k1"),
        ?assertMatch(#{kind := unexpected_response}, Error),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Error]), ?SECRET))
    end).

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    [
        {Message, fun() ->
            run([], fun(Client, Stub) ->
                {error, Error} = Call(Client),
                ?assertMatch(#{kind := invalid_argument}, Error),
                ?assertEqual(list_to_binary(Message), map_get(message, Error)),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Call, Message} <- [
            {
                fun(Client) -> permitio_api_keys:list(Client, #{project => ~"p1"}) end,
                "list_api_keys: the options have no project"
            },
            {
                fun(Client) -> permitio_api_keys:list(Client, #{proj_id => undefined}) end,
                "list_api_keys: proj_id is not set. Leave it out"
            },
            {
                fun(Client) -> permitio_api_keys:get(Client, "k1") end,
                "get_api_key: api_key_id " ++ Text
            },
            {
                fun(Client) -> permitio_api_keys:get(Client, ~"scope") end,
                "get_api_key: api_key_id is scope, which is no key. Use the ID of an API key"
            },
            {
                fun(Client) -> permitio_api_keys:get(Client, fun() -> ~"scope" end) end,
                "get_api_key: api_key_id is scope, which is no key. Use the ID of an API key"
            },
            {
                fun(Client) -> permitio_api_keys:get_environment_key(Client, ~"shop", null) end,
                "get_environment_api_key: env_id " ++ Text
            },
            {
                fun(Client) -> permitio_api_keys:create(Client, #{object_type => ~"org"}) end,
                "create_api_key: api_key needs the field organization_id"
            },
            {
                fun(Client) -> permitio_api_keys:delete(Client, ~"a/b") end,
                "delete_api_key: api_key_id has a slash or a control character"
            },
            {
                fun(Client) -> permitio_api_keys:rotate_secret(Client, ~" ") end,
                "rotate_api_key: api_key_id is blank"
            }
        ]
    ].

%% Without a scope, so a call that looked one up would send one more request.
run(Plan, Fun) ->
    permitio_fixture:run(#{scope => unset}, Plan, Fun).

api_key() ->
    #{
        id => ~"k1",
        organization_id => ~"o",
        object_type => ~"env",
        access_level => ~"admin",
        owner_type => ~"member",
        created_at => ~"2026-01-02T03:04:05Z"
    }.
