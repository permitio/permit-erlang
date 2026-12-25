-module(permitio_error_tests).

-include_lib("eunit/include/eunit.hrl").

-define(KEY, "canary-canary-canary").
-define(API_CHECK, "Check the API URL, and that this machine can reach it").
-define(PDP_CHECK, "Check that the PDP is running, and that the PDP URL is right").
-define(LOOPBACK, ". Inside a container, localhost is that container and not its host").
-define(CLOUD_CHECK, "Check that this machine can reach it").
-define(CONTAINER_ONLY, "Only the PDP container serves this call. The cloud PDP does not").

%%% Errors of the SDK itself

makes_an_error_without_a_reply_test() ->
    ?assertEqual(
        #{
            kind => invalid_argument,
            operation => ~"get_user",
            message => ~"get_user: user_id is blank"
        },
        permitio_error:new(invalid_argument, ~"get_user", [~"user_id", ~" is blank"])
    ).

%%% Replies

takes_the_kind_from_the_status_test_() ->
    [
        {
            integer_to_list(Status),
            ?_assertEqual(
                #{
                    kind => Kind,
                    operation => ~"get_user",
                    status => Status,
                    message => <<"get_user: status ", (integer_to_binary(Status))/binary>>
                },
                reply(api(), Status, ~"")
            )
        }
     || {Status, Kind} <- [
            {400, api},
            {401, unauthorized},
            {403, forbidden},
            {404, not_found},
            {408, api},
            {409, conflict},
            {422, validation},
            {429, rate_limited},
            {499, api},
            {500, server},
            {503, server},
            {599, server}
        ]
    ].

reads_the_error_of_the_api_test() ->
    Body =
        ~"""
    {"id": "req-1", "title": "The title", "error_code": "NOT_FOUND",
     "message": "No user 'nobody'", "support_link": null, "additional_info": {"deep": [1]}}
    """,
    ?assertEqual(
        #{
            kind => not_found,
            operation => ~"get_user",
            status => 404,
            code => ~"NOT_FOUND",
            detail => ~"No user 'nobody'",
            request_id => ~"req-1",
            additional_info => #{~"deep" => [1]},
            message =>
                ~"get_user: status 404 NOT_FOUND: No user 'nobody' (request req-1)"
        },
        reply(api(), 404, Body)
    ).

a_byte_that_is_no_text_spoils_only_itself_test() ->
    Body = <<
        ~B({"id": "req-1", "error_code": "CONFLICT", "message": "the name a)/binary,
        255,
        ~B(b", "additional_info": {"name": ")/binary,
        16#E2,
        ~B("}})/binary
    >>,
    ?assertEqual(
        #{
            kind => conflict,
            operation => ~"get_user",
            status => 409,
            code => ~"CONFLICT",
            detail => ~"the name a\x{FFFD}b",
            request_id => ~"req-1",
            additional_info => #{~"name" => ~"\x{FFFD}"},
            message => ~"get_user: status 409 CONFLICT: the name a\x{FFFD}b (request req-1)"
        },
        reply(api(), 409, Body)
    ).

half_of_a_surrogate_pair_spoils_only_itself_test_() ->
    [
        {Title, fun() ->
            Body = <<
                ~B({"error_code": "CONFLICT", "message": ")/binary, Escaped/binary, ~B("})/binary
            >>,
            ?assertMatch(#{code := ~"CONFLICT", detail := Text}, reply(api(), 409, Body))
        end}
     || {Title, Escaped, Text} <- [
            {"first half", ~B(a\ud800b), ~"a\x{FFFD}b"},
            {"second half", ~B(a\uDC00b), ~"a\x{FFFD}b"},
            {"halves in the wrong order", ~B(\ude00\ud83d), ~"\x{FFFD}\x{FFFD}"},
            {"half before a pair", ~B(\ud800\ud83d\ude00), ~"\x{FFFD}\x{1F600}"},
            {"half before another escape", ~B(\ud800\u0041), ~"\x{FFFD}A"},
            {"pair", ~B(\uD83D\uDE00), ~"\x{1F600}"},
            {"escaped backslash", ~B(a\\ud800b), ~B(a\ud800b)}
        ]
    ].

lists_the_fields_that_failed_validation_test() ->
    Body =
        ~"""
    {"detail": [
      {"loc": ["body", 0, "email"], "msg": "invalid", "type": "value_error", "input": "typed"},
      {"msg": "too long", "type": ""}]}
    """,
    Error = reply(api(), 422, Body),
    ?assertEqual(
        [
            #{location => ~"body.0.email", message => ~"invalid", type => ~"value_error"},
            #{location => ~"", message => ~"too long"}
        ],
        maps:get(fields, Error)
    ),
    ?assertEqual(~"body.0.email: invalid; too long", maps:get(detail, Error)),
    ?assertEqual(
        ~"get_user: status 422: body.0.email: invalid; too long", maps:get(message, Error)
    ).

%% The API gives the reasons for a refused condition set only here.
lists_the_reports_on_a_refused_condition_set_test() ->
    Report = #{
        ~"code" => ~"UNDECLARED_REFERENCE",
        ~"message" => ~"no such attribute",
        ~"reference" => ~"subject.years",
        ~"surface" => null,
        ~"source_span" => #{~"start" => 0, ~"end" => 12}
    },
    Other = #{~"message" => ~"bad parent", ~"reference" => null},
    Info = #{~"reports" => [Report, Other]},
    Error = reply(api(), 422, #{
        ~"id" => ~"req-1",
        ~"error_code" => ~"INVALID_INPUT",
        ~"message" => ~"Fix each report.",
        ~"additional_info" => Info
    }),
    ?assertEqual(Info, maps:get(additional_info, Error)),
    ?assertEqual(
        [
            #{
                location => ~"subject.years",
                message => ~"no such attribute",
                type => ~"UNDECLARED_REFERENCE"
            },
            #{location => ~"", message => ~"bad parent"}
        ],
        maps:get(fields, Error)
    ),
    ?assertEqual(
        <<
            "get_user: status 422 INVALID_INPUT: Fix each report. ",
            "subject.years: no such attribute; bad parent (request req-1)"
        >>,
        maps:get(message, Error)
    ).

reads_the_detail_of_an_error_test_() ->
    [
        {
            iolist_to_binary(permitio_json:encode(Body)),
            ?_assertEqual(Detail, maps:get(detail, reply(api(), 400, Body), none))
        }
     || {Body, Detail} <- [
            {#{~"detail" => ~"Not Found"}, ~"Not Found"},
            {#{~"title" => ~"The title"}, ~"The title"},
            {#{~"title" => ~"The title", ~"detail" => [#{~"msg" => ~"bad"}]}, ~"bad"},
            {#{~"message" => ~"first", ~"detail" => ~"second", ~"title" => ~"third"}, ~"first"},
            {#{~"message" => ~" \n", ~"title" => ~"The title"}, ~"The title"},
            {#{~"detail" => #{~"error" => ~"built-in", ~"token" => ~"sent"}}, ~"built-in"},
            {#{~"detail" => #{~"errors" => ~"built-in", ~"token" => ~"sent"}}, ~"built-in"},
            {
                #{
                    ~"detail" => #{
                        ~"errors" => #{
                            ~"error-0" => #{
                                ~"message" => ~"Field required",
                                ~"location" => [~"conditions", ~"allOf", 0, ~"user.age"]
                            },
                            ~"error-1" => #{~"message" => ~"bad", ~"location" => ~"conditions"},
                            ~"error-2" => null,
                            ~"other" => #{~"message" => ~"unknown"}
                        }
                    }
                },
                ~"conditions.allOf.0.user.age: Field required; bad"
            },
            {
                #{
                    ~"detail" => [#{~"loc" => [~"a", null, 1.5, ~"b"], ~"msg" => ~"bad"}],
                    ~"additional_info" => #{~"hint" => 1}
                },
                ~"a.b: bad"
            },
            {
                #{
                    ~"detail" => [#{~"msg" => ~"one"}],
                    ~"additional_info" => #{~"errors" => [#{~"msg" => ~"two"}]}
                },
                ~"two"
            }
        ]
    ].

lists_at_most_ten_fields_in_the_message_test_() ->
    [
        ?_assertEqual(
            {Count, End},
            begin
                Fields = lists:duplicate(Count, #{~"loc" => [~"body"], ~"msg" => ~"bad"}),
                Error = reply(api(), 422, #{~"detail" => Fields}),
                Start = binary:copy(~"body: bad; ", 9),
                <<Start:(byte_size(Start))/binary, Rest/binary>> = maps:get(detail, Error),
                {length(maps:get(fields, Error)), Rest}
            end
        )
     || {Count, End} <- [
            {10, ~"body: bad"}, {11, ~"body: bad; and 1 more"}, {30, ~"body: bad; and 20 more"}
        ]
    ].

a_body_that_is_no_error_of_the_api_says_nothing_test_() ->
    [
        {Body, fun() ->
            Error = reply(api(), 500, Body),
            ?assertNot(is_map_key(detail, Error)),
            ?assertNot(is_map_key(fields, Error)),
            ?assertEqual(~"get_user: status 500", maps:get(message, Error))
        end}
     || Body <- [
            ~"<html>canary</html>",
            ~"canary",
            ~"null",
            ~"[]",
            ~B(["canary"]),
            ~B("canary"),
            ~B({"message": "canary"),
            ~B({message: 'canary'}),
            ~B({"message": {"a": "canary"}}),
            ~B({"message": "", "id": 7, "error_code": [], "title": null}),
            ~B({"detail": [null, 1, "canary", {"loc": "canary"}, {"msg": 1}]}),
            ~B({"detail": {"errors": 7, "error": [[]], "reports": {"error-1": 1}}}),
            <<"{\"x\": ", (binary:copy(~"[", 100_000))/binary>>,
            <<255, 254>>
        ]
    ].

a_body_that_is_cut_off_keeps_the_status_test() ->
    Body = ~B({"message": "m", "detail": [{"loc": ["a", 1], "msg": "b"}], "additional_info": {}}),
    [
        ?assertEqual(
            #{
                kind => api,
                operation => ~"get_user",
                status => 400,
                message => ~"get_user: status 400"
            },
            reply(api(), 400, binary:part(Body, 0, Length))
        )
     || Length <- lists:seq(0, byte_size(Body) - 1)
    ],
    ?assertEqual(~"m a.1: b", maps:get(detail, reply(api(), 400, Body))).

gives_any_additional_info_test_() ->
    [
        ?_assertEqual(
            Info, maps:get(additional_info, reply(api(), 400, #{~"additional_info" => Info}))
        )
     || Info <- [~"text", [1, true], #{}, false, 0, 1.5]
    ].

leaves_out_additional_info_that_is_null_test() ->
    Error = reply(api(), 400, #{~"message" => ~"m", ~"additional_info" => null}),
    ?assertNot(is_map_key(additional_info, Error)).

gives_the_id_of_the_request_test_() ->
    [
        {Title, fun() ->
            Response = response(Status, Headers, Body),
            Error = permitio_error:from_reply(api(), Response),
            ?assertEqual(Id, maps:get(request_id, Error, none))
        end}
     || {Title, Status, Headers, Body, Id} <- [
            {"body", 400, #{~"x-request-id" => ~"two"}, ~B({"id": "one"}), ~"one"},
            {"header", 400, #{~"x-request-id" => ~"two"}, ~B({"id": 7}), ~"two"},
            {"header next to a blank ID", 400, #{~"x-request-id" => ~"two"}, ~B({"id": ""}),
                ~"two"},
            {"header of a redirect", 302, #{~"x-request-id" => ~"two"}, ~"", ~"two"},
            {"key as an ID", 400, #{~"x-request-id" => <<?KEY>>}, ~"", ~"[REDACTED]"},
            {"none", 400, #{}, ~"", none}
        ]
    ].

gives_the_wait_of_a_429_test_() ->
    [
        ?_assertEqual(Wait, maps:get(retry_after, Error, none))
     || {Status, Header, Wait} <- [
            {429, ~"7", 7000},
            {429, ~"3600", 3600000},
            {429, ~"Thu, 01 Jan 1970 00:00:00 GMT", 0},
            {429, ~"soon", none},
            {503, ~"7", none}
        ],
        Error <- [
            permitio_error:from_reply(api(), response(Status, #{~"retry-after" => Header}, ~""))
        ]
    ].

does_not_follow_a_redirect_test() ->
    ?assertEqual(
        #{
            kind => unexpected_response,
            operation => ~"get_user",
            status => 302,
            message =>
                ~"get_user: status 302, a redirect, which the client does not follow"
        },
        reply(api(), 302, ~B({"message": "canary"}))
    ).

%%% Hints

says_what_to_check_after_a_reply_test_() ->
    [
        {Title, ?_assertEqual(Hint, hint(reply(Context, Status, Body)))}
     || {Title, Context, Status, Body, Hint} <- [
            {"unknown path of the API", api(), 404, ~B({"detail": "Not Found"}), <<
                "If the object exists, check the API URL: ",
                "the API answers an unknown path like this too"
            >>},
            {"missing object", api(), 404, ~B({"detail": "Task not found"}), none},
            {"missing object with a code", api(), 404,
                ~B({"error_code": "NOT_FOUND", "message": "Not Found"}), none},
            {"missing object with an ID", api(), 404, ~B({"id": "1", "message": "Not Found"}),
                none},
            {"empty 404 of the API", api(), 404, ~"", none},
            {"other status of the API", api(), 400, ~B({"detail": "Not Found"}), none},
            {"401 of the API", api(), 401, ~"", none},
            {"404 of the PDP", pdp(), 404, ~B({"detail": "Not Found"}), none},
            {"401 of the PDP", pdp(), 401, ~"",
                ~"Check that the PDP runs with the same API key as this client"},
            {"403 of the PDP", pdp(), 403, ~"",
                ~"Check that the PDP runs with the same API key as this client"},
            {"401 of the cloud PDP", cloud(), 401, ~"", ~"Check the API key"},
            {"403 of the cloud PDP", cloud(), 403, ~"", ~"Check the API key"},
            {"change that did not arrive", pdp(), 424, ~"",
                ~"Permit made the change, and it did not reach the PDP within the wait"},
            {"500 of the PDP", pdp(), 500, ~"", none},
            {"empty 404", container_only(), 404, ~"", <<?CONTAINER_ONLY>>},
            {"blank 404", container_only(), 404, ~" \r\n", <<?CONTAINER_ONLY>>},
            {"404 with a body", container_only(), 404, ~B({"detail": "no such user"}), none},
            {"404 with a body that is not UTF-8", container_only(), 404, <<255>>, none},
            {"405", container_only(), 405, ~B({"detail": "Method Not Allowed"}), <<
                ?CONTAINER_ONLY
            >>},
            {"501", container_only(), 501, ~"", <<?CONTAINER_ONLY>>},
            {"500", container_only(), 500, ~"", none},
            {"empty 404 of another call", cloud(), 404, ~"", none},
            {"all tenants", (container_only())#{operation := ~"check_in_all_tenants"}, 404, ~"",
                <<?CONTAINER_ONLY, ". There, permitio:get_user_permissions/2 returns the user's ",
                    "permissions in every tenant">>}
        ]
    ].

%% The text after the status and the detail, which end before the first `. `.
hint(#{message := Message}) ->
    case binary:split(Message, ~". ") of
        [_, Hint] -> Hint;
        [_] -> none
    end.

%%% Calls without a reply

says_why_there_is_no_reply_test_() ->
    [
        {atom_to_list(Reason), fun() ->
            Message = <<
                "get_user: no reply from the Permit API at https://api.permit.io (",
                Words/binary,
                "). " ?API_CHECK
            >>,
            Expected = #{kind => connection, operation => ~"get_user", message => Message},
            ?assertEqual(Expected, permitio_error:from_failure(api(), {not_sent, Reason})),
            ?assertEqual(Expected, permitio_error:from_failure(api(), {sent, Reason}))
        end}
     || {Reason, Words} <- [
            {econnrefused, ~"connection refused"},
            {econnreset, ~"connection reset by peer"},
            {ehostunreach, ~"host is unreachable"},
            {nxdomain, ~"host not found"},
            {closed, ~"connection closed"},
            {bad_certificate, <<
                "the TLS handshake failed. ",
                "The certificate of the server may be for another host name"
            >>},
            {handshake_failure, <<
                "the TLS handshake failed. ",
                "The certificate of the server may be for another host name"
            >>},
            {tls_failed, <<
                "the TLS handshake failed. ",
                "The certificate of the server may be for another host name"
            >>},
            {unknown_ca,
                ~"the certificate of the server is not from an authority that this system knows"},
            {certificate_expired, ~"the certificate of the server has expired"},
            {proxy_refused, ~"the proxy refused the connection"},
            {protocol_version, ~"protocol version"},
            {failed, ~"failed"}
        ]
    ].

says_what_to_check_without_a_reply_test_() ->
    [
        {Title, fun() ->
            #{message := NoReply} = permitio_error:from_failure(Context, {not_sent, closed}),
            ?assertEqual(
                <<"get_user: no reply from ", Server/binary, " (connection closed). ",
                    Check/binary>>,
                NoReply
            ),
            ?assertEqual(
                #{
                    kind => timeout,
                    operation => ~"get_user",
                    message =>
                        <<"get_user: no complete reply from ", Server/binary, " within 1500 ms. ",
                            Check/binary>>
                },
                permitio_error:from_failure(Context, timeout)
            )
        end}
     || {Title, Context, Server, Check} <- [
            {"API", api(), ~"the Permit API at https://api.permit.io", <<?API_CHECK>>},
            {"PDP on this machine", pdp(), ~"the PDP at http://localhost:7766",
                <<?PDP_CHECK, ?LOOPBACK>>},
            {"PDP elsewhere", container_only(), ~"the PDP at http://pdp:7000", <<?PDP_CHECK>>},
            {"cloud PDP", cloud(), ~"the PDP at https://cloudpdp.api.permit.io", <<?CLOUD_CHECK>>}
        ]
    ].

a_proxy_that_wants_a_login_does_not_work_test() ->
    ?assertEqual(
        #{
            kind => connection,
            operation => ~"get_user",
            message => <<
                "get_user: no reply from the Permit API at https://api.permit.io (the proxy asked ",
                "for a user name and a password, which this client cannot send). Use a proxy ",
                "without a login"
            >>
        },
        permitio_error:from_failure(api(), {not_sent, proxy_wants_a_login})
    ).

a_client_that_was_stopped_is_closed_test_() ->
    [
        ?_assertEqual(
            #{
                kind => closed,
                operation => ~"get_user",
                message => ~"get_user: the client was stopped before the call ended"
            },
            permitio_error:from_failure(api(), {Stage, stopped})
        )
     || Stage <- [sent, not_sent]
    ].

says_why_a_reply_cannot_be_read_test_() ->
    [
        {atom_to_list(Why), fun() ->
            Start = ~"get_user: unexpected reply ",
            Server = ~"from the Permit API at https://api.permit.io: ",
            ?assertEqual(
                #{
                    kind => unexpected_response,
                    operation => ~"get_user",
                    status => 200,
                    message => <<Start/binary, "with status 200 ", Server/binary, Words/binary>>
                },
                permitio_error:from_failure(api(), {unreadable, Why, 200})
            ),
            ?assertEqual(
                #{
                    kind => unexpected_response,
                    operation => ~"get_user",
                    message => <<Start/binary, Server/binary, Words/binary>>
                },
                permitio_error:from_failure(api(), {unreadable, Why, none})
            )
        end}
     || {Why, Words} <- [
            {too_long, ~"the body is longer than 64 MiB"},
            {no_clear_length, ~"it does not say how long its body is"},
            {not_http, ~"it is not HTTP/1.1"},
            {bad_chunk, ~"a chunk of its body is broken"},
            {headers_too_long, ~"its headers are too long"},
            {bad_status, ~"its status is no HTTP status"}
        ]
    ].

says_why_the_content_of_a_reply_cannot_be_used_test() ->
    Response = response(200, #{~"x-request-id" => ~"req-1"}, ~"{}"),
    ?assertEqual(
        #{
            kind => unexpected_response,
            operation => ~"get_user",
            status => 200,
            request_id => ~"req-1",
            message => <<
                "get_user: unexpected reply with status 200 from the Permit API at ",
                "https://api.permit.io: key is missing"
            >>
        },
        permitio_error:unexpected(api(), Response, ~"key is missing")
    ).

%%% Deleted already

knows_the_answer_for_an_object_that_is_not_there_test_() ->
    [
        {Title, ?_assertEqual(Expected, permitio_error:is_gone(response(Status, #{}, Body)))}
     || {Title, Status, Body, Expected} <- [
            {"code", 404, ~B({"error_code": "NOT_FOUND"}), true},
            {"code next to a byte that is no text", 404,
                <<~B({"error_code": "NOT_FOUND", "message": ")/binary, 255, ~B("})/binary>>, true},
            {"no tenant member", 404, ~B({"detail": "No such user found under tenant acme"}), true},
            {"other code", 404,
                ~B({"error_code": "X", "message": "No such user found under tenant acme"}), false},
            {"other text", 404, ~B({"detail": "Not Found"}), false},
            {"gateway", 404, ~"<html>", false},
            {"empty", 404, ~"", false},
            {"other status", 410, ~B({"error_code": "NOT_FOUND"}), false},
            {"server error", 500, ~B({"error_code": "NOT_FOUND"}), false}
        ]
    ].

%%% Credentials

holds_no_credential_test_() ->
    Bodies = [
        ~B({"id": "K", "title": "K", "error_code": "K", "message": "K",
            "additional_info": {"K": ["K", {"a": "K"}]}}),
        ~B({"K": "K", "detail": [{"loc": ["K"], "msg": "K", "type": "K", "input": "K"}]}),
        ~B({"detail": {"token": "K", "errors": {"error-K": {"message": "K", "type": "K",
            "location": ["K"]}}}}),
        ~"K"
    ],
    Headers = #{~"x-request-id" => <<?KEY>>, ~"retry-after" => <<?KEY>>},
    [
        {lists:flatten(io_lib:format("~p ~s", [Status, Body])), fun() ->
            Filled = binary:replace(Body, ~"K", <<"x " ?KEY>>, [global]),
            Response = response(Status, Headers, Filled),
            holds_no_key(permitio_error:from_reply(Context, Response)),
            holds_no_key(permitio_error:unexpected(Context, Response, Filled))
        end}
     || Context <- [api(), pdp()],
        Status <- [302, 400, 401, 404, 422, 429, 500],
        Body <- Bodies
    ].

holds_no_key(Error) ->
    Printed = iolist_to_binary(io_lib:format("~0tp", [Error])),
    ?assertEqual(nomatch, binary:match(Printed, ~"canary"), Printed).

hides_a_credential_in_the_address_of_the_server_test() ->
    #{server := Server} = Context = pdp(),
    WithKey = Context#{server := Server#{url := <<"http://", ?KEY, ".example.com">>}},
    holds_no_key(permitio_error:from_failure(WithKey, timeout)),
    holds_no_key(permitio_error:from_failure(WithKey, {not_sent, nxdomain})),
    holds_no_key(permitio_error:from_failure(WithKey, {unreadable, not_http, none})),
    holds_no_key(permitio_error:unexpected(WithKey, response(200, #{}, ~""), ~"x")).

each_text_is_one_line_test() ->
    Text = <<"a\r\nb", 16#2028/utf8, "c">>,
    Error = reply(api(), 422, #{
        ~"id" => Text,
        ~"error_code" => Text,
        ~"message" => Text,
        ~"detail" => [#{~"loc" => [Text], ~"msg" => Text, ~"type" => Text}]
    }),
    ?assertEqual(
        #{
            kind => validation,
            operation => ~"get_user",
            status => 422,
            code => ~"a b c",
            detail => ~"a b c a b c: a b c",
            request_id => ~"a b c",
            fields => [#{location => ~"a b c", message => ~"a b c", type => ~"a b c"}],
            message => ~"get_user: status 422 a b c: a b c a b c: a b c (request a b c)"
        },
        Error
    ).

%% The body is as long as an error reply can be.
gives_at_most_a_thousand_fields_test_() ->
    {timeout, 10, fun() ->
        Field = ~B({"msg":"a"},),
        Count = 1_048_576 div byte_size(Field),
        Body = <<"{\"detail\":[", (binary:copy(Field, Count))/binary, "0]}">>,
        #{detail := Detail, fields := Fields} = reply(api(), 422, Body),
        More = integer_to_binary(Count - 10),
        ?assertEqual(<<(binary:copy(~"a; ", 10))/binary, "and ", More/binary, " more">>, Detail),
        ?assertEqual(1000, length(Fields))
    end}.

%% A proxy config can have hundreds of mapping rules with a secret in each, and its error can have a
%% field for each rule. How often a secret is opened shows how often it is prepared.
prepares_the_secrets_once_for_all_fields_test() ->
    Opened = fun(Count) ->
        Counter = counters:new(1, []),
        Secret = fun() ->
            ok = counters:add(Counter, 1, 1),
            <<?KEY>>
        end,
        Field = #{~"loc" => [<<?KEY>>], ~"msg" => <<?KEY>>, ~"type" => <<?KEY>>},
        Body = #{~"detail" => lists:duplicate(Count, Field)},
        #{fields := Fields} = Error = reply((api())#{secrets := [Secret]}, 422, Body),
        holds_no_key(Error),
        ?assertEqual(Count, length(Fields)),
        counters:get(Counter, 1)
    end,
    ?assertEqual(Opened(1), Opened(100)).

%%% Helpers

reply(Context, Status, #{} = Body) ->
    reply(Context, Status, iolist_to_binary(permitio_json:encode(Body)));
reply(Context, Status, Body) ->
    permitio_error:from_reply(Context, response(Status, #{}, Body)).

response(Status, Headers, Body) ->
    #{status => Status, headers => Headers, body => Body}.

api() ->
    context(#{kind => api, url => ~"https://api.permit.io"}).

pdp() ->
    context(#{kind => pdp, url => ~"http://localhost:7766", is_loopback => true}).

cloud() ->
    context(#{kind => pdp, url => ~"https://cloudpdp.api.permit.io", is_cloud => true}).

container_only() ->
    (context(#{kind => pdp, url => ~"http://pdp:7000"}))#{container_only := true}.

context(#{url := Url} = Server) ->
    [_, Host] = binary:split(Url, ~"//"),
    #{
        operation => ~"get_user",
        server => maps:merge(
            #{host => Host, path => ~"", is_cloud => false, is_loopback => false}, Server
        ),
        limit => 1500,
        secrets => [permitio_hidden:wrap(<<?KEY>>)],
        container_only => false
    }.
