-module(permitio_user_invites_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [invite()], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_user_invites:list(Client, #{
            role => ~"admin", tenant => ~"a b", search => ~"x&y", page => 2, per_page => 5
        }),
        ?assertMatch(#{items := [#{id := ~"1"}], total_count := 7, page_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/user_invites?role=admin&tenant=a%20b&search=x%26y",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([invites([]), invites([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_user_invites:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_user_invites:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/user_invites?page=1", none},
                {~"GET", ~"/v2/facts/p/e/user_invites?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [invites([invite()]), invites([(invite())#{id => ~"2"}]), invites([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_user_invites:all(Client, #{tenant => ~"acme"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Invites} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{id := ~"1"}, #{id := ~"2"}], Invites),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/user_invites?tenant=acme&page=1&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/user_invites?tenant=acme&page=2&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/user_invites?tenant=acme&page=3&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_personal_data_test() ->
    Reply = (invite())#{first_name => ~"Ann", last_name => ~"Lee"},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{email := Email, first_name := FirstName, key := null} = Invite} =
            permitio_user_invites:get(Client, ~"a|b"),
        ?assertEqual({~"ann@example.com", ~"Ann"}, {Email(), FirstName()}),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Invite]), "ann@example|Ann|Lee")),
        ?assertEqual(
            [{~"GET", ~"/v2/facts/p/e/user_invites/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_sends_null_for_what_is_not_there_yet_test() ->
    permitio_fixture:run([{reply, 200, invite()}], fun(Client, Stub) ->
        {ok, Invite} = permitio_user_invites:create(Client, #{
            email => ~"ann@example.com",
            role_id => ~"r",
            tenant_id => ~"t",
            status => ~"pending",
            first_name => ~"Ann"
        }),
        ?assertMatch(#{id := ~"1", status := ~"pending"}, Invite),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/user_invites", #{
                    ~"email" => ~"ann@example.com",
                    ~"role_id" => ~"r",
                    ~"tenant_id" => ~"t",
                    ~"status" => ~"pending",
                    ~"first_name" => ~"Ann",
                    ~"last_name" => null,
                    ~"key" => null,
                    ~"resource_instance_id" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The update needs every field, so the usual way is to change one of an invite.
update_takes_the_fields_of_an_invite_test() ->
    Plan = [{reply, 200, invite()}, {reply, 200, invite()}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Invite} = permitio_user_invites:get(Client, ~"a|b"),
        Fields = maps:with(
            [
                email,
                first_name,
                key,
                last_name,
                resource_instance_id,
                role_id,
                status,
                tenant_id
            ],
            Invite
        ),
        {ok, Updated} = permitio_user_invites:update(Client, ~"a|b", Fields#{key := ~"ann"}),
        ?assertMatch(#{id := ~"1"}, Updated),
        ?assertEqual(
            {~"PATCH", ~"/v2/facts/p/e/user_invites/a%7Cb", #{
                ~"email" => ~"ann@example.com",
                ~"role_id" => ~"r",
                ~"tenant_id" => ~"t",
                ~"status" => ~"pending",
                ~"first_name" => null,
                ~"last_name" => null,
                ~"key" => ~"ann",
                ~"resource_instance_id" => null
            }},
            lists:last(permitio_fixture:sent(Stub))
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_user_invites:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/facts/p/e/user_invites/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

approve_returns_the_user_test() ->
    Plan = [{reply, 200, invite()}, {reply, 200, user(~"ann")}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, #{email := Email}} = permitio_user_invites:get(Client, ~"a|b"),
        {ok, User} = permitio_user_invites:approve(Client, ~"a|b", #{
            email => Email, key => ~"ann"
        }),
        ?assertMatch(#{key := ~"ann", roles := []}, User),
        ?assertEqual(
            {~"POST", ~"/v2/facts/p/e/user_invites/a%7Cb/approve", #{
                ~"email" => ~"ann@example.com", ~"key" => ~"ann", ~"attributes" => null
            }},
            lists:last(permitio_fixture:sent(Stub))
        )
    end).

%% What the server wrote can have personal data that the caller did not send.
the_error_of_a_refused_approval_shows_no_text_of_the_reply_test() ->
    Text = ~"The invite is for bea@example.org",
    Body = #{
        id => ~"r1",
        error_code => ~"INVITE_REFUSED",
        message => Text,
        detail => [#{loc => [~"email"], msg => ~"not bea@example.org"}],
        additional_info => #{email => ~"bea@example.org"}
    },
    permitio_fixture:run([{reply, 400, Body}], fun(Client, _) ->
        {error, Error} = approve(Client),
        ?assertMatch(
            #{
                kind := api,
                operation := ~"approve_user_invite",
                status := 400,
                code := ~"INVITE_REFUSED",
                request_id := ~"r1",
                message :=
                    <<
                        "approve_user_invite: status 400 INVITE_REFUSED (request r1). Check that ",
                        "the invite is not approved already, and that the email is that of the ",
                        "invite"
                    >>
            },
            Error
        ),
        [
            ?assertEqual(nomatch, string:find(io_lib:format(Format, [Error]), "bea@"))
         || Format <- ["~p", "~tp", "~0tp"]
        ],
        #{detail := Detail} = Error,
        ?assertEqual(<<Text/binary, " email: not bea@example.org">>, Detail()),
        ?assertMatch(
            #{
                detail := <<"The invite is for ", _/binary>>,
                fields := [#{location := ~"email", message := ~"not bea@example.org"}],
                additional_info := #{~"email" := ~"bea@example.org"}
            },
            permitio:reveal(Error)
        )
    end).

%% Only for this status, so that the other errors say what is wrong.
other_errors_of_an_approval_show_the_text_of_the_reply_test() ->
    permitio_fixture:run([{reply, 409, #{message => ~"It is there"}}], fun(Client, _) ->
        ?assertMatch(
            {error, #{
                detail := ~"It is there", message := ~"approve_user_invite: status 409: It is there"
            }},
            approve(Client)
        )
    end).

%% The PDP container does not serve invites. A view that waits for the PDP can use them too.
always_asks_the_api_test() ->
    Scope = #{organization_id => ~"o", project_id => ~"p", environment_id => ~"e"},
    Options = #{facts_via_pdp => true, scope => unset},
    Plan = [{reply, 200, Scope}, {reply, 200, invite()}],
    permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, 5000),
        {ok, _} = permitio_user_invites:get(View, ~"1"),
        ?assertEqual(
            {~"GET", ~"/v2/facts/p/e/user_invites/1", none},
            lists:last(permitio_fixture:sent(Stub))
        ),
        ?assertEqual([none, none], permitio_fixture:header(Stub, ~"x-wait-timeout"))
    end).

%% What is refused, before a request is sent

refuses_test_() ->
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
            {list(#{status => ~"pending"}), "list_user_invites: the options have no status"},
            {
                list(#{role => ~""}),
                "list_user_invites: role is blank. Give a value, or leave it out"
            },
            {
                list(#{tenant => ~" "}),
                "list_user_invites: tenant is blank. Give a value, or leave it out"
            },
            {list(#{tenant => null}), "list_user_invites: tenant is not set. Leave it out"},
            {
                fun(Client) -> permitio_user_invites:get(Client, ~"") end,
                "get_user_invite: user_invite_id is blank"
            },
            {
                fun(Client) ->
                    permitio_user_invites:create(Client, #{
                        email => ~"ann@example.com", role => ~"admin"
                    })
                end,
                "create_user_invite: invite has no field role"
            },
            {
                fun(Client) ->
                    permitio_user_invites:create(Client, #{email => ~"ann@example.com"})
                end,
                "create_user_invite: invite needs the field role_id"
            },
            {
                fun(Client) ->
                    permitio_user_invites:update(Client, ~"1", #{
                        email => ~"ann@example.com",
                        role_id => ~"r",
                        tenant_id => ~"t",
                        status => ~"pending"
                    })
                end,
                "update_user_invite: update needs the field first_name: a value, or null to clear "
                "it"
            },
            {
                fun(Client) -> permitio_user_invites:delete(Client, 1) end,
                "delete_user_invite: user_invite_id must be text as a binary, such as ~\"alice\""
            },
            {
                fun(Client) -> permitio_user_invites:approve(Client, ~"1", #{key => ~"ann"}) end,
                "approve_user_invite: approval needs the field email"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_user_invites:list(Client, Options) end.

approve(Client) ->
    permitio_user_invites:approve(Client, ~"1", #{email => ~"ann@example.com", key => ~"ann"}).

%% Replies

invites(Invites) ->
    {reply, 200, #{data => Invites}}.

invite() ->
    (common())#{
        email => ~"ann@example.com",
        first_name => null,
        key => null,
        last_name => null,
        resource_instance_id => null,
        role_id => ~"r",
        status => ~"pending",
        tenant_id => ~"t"
    }.

user(Key) ->
    (common())#{key => Key}.

common() ->
    #{
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
