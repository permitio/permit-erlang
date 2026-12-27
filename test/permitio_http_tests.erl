-module(permitio_http_tests).

-include_lib("eunit/include/eunit.hrl").

%% The callback of a handler of `logger`.
-export([log/2]).

-define(KEY, ~"permit_key_FAKEFAKEFAKE").
-define(YES, ~"{\"allow\":true}").
-define(NO, ~"{\"allow\":false}").
-define(OK, ~"HTTP/1.1 200 OK\r\n").
-define(MIB, 1048576).
-define(RANDOM_INPUTS, 1000).

%% Reading replies

reads_a_reply_test_() ->
    [
        {Title, fun() ->
            run([{raw, Bytes}], fun(Context) ->
                {Next, {ok, #{status := Read, body := Text}}} = ask(connect(Context)),
                ?assertEqual({keep, Status, Body}, {Next, Read, Text})
            end)
        end}
     || {Title, Bytes, Status, Body} <- [
            {"with a length", with_length(~"14", ?YES), 200, ?YES},
            {"with an empty body", with_length(~"0", ~""), 200, ~""},
            {"with one length twice", [?OK, with_header(~"14"), with_rest(~"14", ?YES)], 200, ?YES},
            {"with header names in any case", [?OK, ~"cOnTeNt-LeNgTh:14\r\n\r\n", ?YES], 200, ?YES},
            {"with spaces around a value", with_length(~" \t 14 \t ", ?YES), 200, ?YES},
            {"204 without a length", ~"HTTP/1.1 204 No Content\r\n\r\n", 204, ~""},
            {"304 without a length", ~"HTTP/1.1 304 Not Modified\r\n\r\n", 304, ~""},
            {"without words after the status", [~"HTTP/1.1 201\r\n", with_rest(~"2", ~"{}")], 201,
                ~"{}"},
            {"in chunks", chunked(~"7\r\n{\"allow\r\n7\r\n\":true}\r\n0\r\n\r\n"), 200, ?YES},
            {"in chunks with extensions, spaces and trailers",
                chunked(~"7;x=1\r\n{\"allow\r\n007 \t\r\n\":true}\r\n0;y\r\nX: y\r\nZ: 1\r\n\r\n"),
                200, ?YES},
            {"in one chunk with a size in capitals", chunked(~"E\r\n{\"allow\":true}\r\n0\r\n\r\n"),
                200, ?YES},
            {"in no chunk", chunked(~"0\r\n\r\n"), 200, ~""},
            {"with 100 trailers", chunked([~"0\r\n", lists:duplicate(100, ~"X: y\r\n"), ~"\r\n"]),
                200, ~""},
            {"with the coding in any case",
                [?OK, ~"TRANSFER-ENCODING: \tChunked \r\n\r\n2\r\n{}\r\n0\r\n\r\n"], 200, ~"{}"},
            {"after informational replies",
                [
                    ~"HTTP/1.1 100 Continue\r\n\r\n",
                    ~"HTTP/1.1 103 Early Hints\r\nLink: x\r\nContent-Length: 5\r\n\r\n",
                    with_length(~"14", ?YES)
                ],
                200, ?YES},
            {"with an error status", [~"HTTP/1.1 404 X\r\n", with_rest(~"2", ~"{}")], 404, ~"{}"},
            {"with a redirect",
                [~"HTTP/1.1 302 X\r\nLocation: http://127.0.0.1:1/\r\n", with_rest(~"0", ~"")], 302,
                ~""},
            {"with 100 headers",
                [?OK, lists:duplicate(100, ~"X-Header: value\r\n"), with_rest(~"14", ?YES)], 200,
                ?YES}
        ]
    ].

reads_a_header_with_many_spaces_in_time_test_() ->
    {timeout, 30, fun() ->
        Name = [~"a", binary:copy(~" ", 60000), ~"b"],
        run([{raw, [?OK, ~"X-Name: ", Name, ~" \t \r\n", with_rest(~"0", ~"")]}], fun(Context) ->
            {keep, {ok, #{headers := Headers}}} = ask(connect(Context), #{}, 1000),
            ?assertEqual(iolist_to_binary(Name), maps:get(~"x-name", Headers))
        end)
    end}.

keeps_the_first_of_two_equal_headers_test() ->
    Bytes = [?OK, ~"X-Name: a\r\nx-name: b\r\n", with_rest(~"0", ~"")],
    run([{raw, Bytes}], fun(Context) ->
        {keep, {ok, #{headers := Headers}}} = ask(connect(Context)),
        ?assertEqual(~"a", maps:get(~"x-name", Headers))
    end).

returns_the_headers_in_small_letters_test() ->
    Bytes = [
        ?OK,
        ~"X-Request-ID:  Abc  \r\nRETRY-AFTER: 5\r\nX-Name: é\r\nX-No:  \r\n",
        with_rest(~"0", ~"")
    ],
    run([{raw, Bytes}], fun(Context) ->
        {keep, {ok, #{headers := Headers}}} = ask(connect(Context)),
        ?assertEqual(
            #{
                ~"x-request-id" => ~"Abc",
                ~"retry-after" => ~"5",
                ~"x-name" => ~"é",
                ~"x-no" => ~"",
                ~"content-length" => ~"0"
            },
            Headers
        )
    end).

says_whether_the_connection_can_be_used_again_test_() ->
    [
        {Title, fun() ->
            run([{raw, [Line, Header, with_rest(~"14", ?YES)]}], fun(Context) ->
                Connection = connect(Context),
                ?assertMatch({Next, {ok, #{body := ?YES}}}, ask(Connection)),
                Next =:= keep orelse ?assertEqual({shutdown, unused}, end_of(Context, Connection))
            end)
        end}
     || {Title, Line, Header, Next} <- [
            {"HTTP/1.1", ?OK, ~"", keep},
            {"HTTP/1.0", ~"HTTP/1.0 200 OK\r\n", ~"", close},
            {"HTTP/1.0 that would stay open", ~"HTTP/1.0 200 OK\r\n", ~"Connection: keep-alive\r\n",
                close},
            {"close", ?OK, ~"Connection: close\r\n", close},
            {"close in a list", ?OK, ~"connection: Keep-Alive,\tCLOSE \r\n", close},
            {"close in a second header", ?OK, ~"Connection: x\r\nConnection: close\r\n", close},
            {"keep-alive", ?OK, ~"Connection: keep-alive\r\n", keep},
            {"a byte that is no text", ?OK, <<"Connection: ", 255, "\r\n">>, keep}
        ]
    ].

refuses_a_reply_that_it_cannot_read_test_() ->
    [
        {Title, fun() ->
            run([{raw, Bytes}], fun(Context) ->
                ?assertEqual(
                    {close, {error, {unreadable, Why, Status}}}, ask(connect(Context))
                )
            end)
        end}
     || {Why, Status, Rows} <- unreadable(), {Title, Bytes} <- Rows
    ].

unreadable() ->
    [
        {no_clear_length, 200, [
            {"no length", [?OK, ~"\r\n", ?YES]},
            {"length and chunks", [?OK, ~"Transfer-Encoding: chunked\r\n", with_rest(~"14", ?YES)]},
            {"two lengths", [?OK, with_header(~"15"), with_rest(~"14", ?YES)]},
            {"two lengths in one header", with_length(~"14, 14", ?YES)},
            {"empty length", with_length(~"", ?YES)},
            {"length with a sign", with_length(~"+14", ?YES)},
            {"negative length", with_length(~"-14", ?YES)},
            {"length that is no number", with_length(~"14x", ?YES)},
            {"length with a line break", [?OK, ~"Content-Length: 1\r\n 4\r\n\r\n", ?YES]},
            {"length of 16 digits", with_length(~"0000000000000014", ?YES)},
            {"gzip", [?OK, ~"Transfer-Encoding: gzip, chunked\r\n\r\n0\r\n\r\n"]},
            {"chunks of chunks", [
                ?OK, ~"Transfer-Encoding: chunked\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n"
            ]},
            {"coding that is no text", [?OK, <<"Transfer-Encoding: ", 255, "\r\n\r\n">>]}
        ]},
        {bad_chunk, 200, [
            {"chunk with a sign", chunked(~"-1\r\n")},
            {"chunk without a size", chunked(~"\r\n")},
            {"chunk that is no number", chunked(~"xyz\r\n")},
            {"chunk of nine digits", chunked(~"00000000e\r\n")},
            {"chunk that is longer than its size", chunked(~"d\r\n{\"allow\":true}\r\n0\r\n\r\n")},
            {"chunk with another end", chunked(~"e\r\n{\"allow\":true}xx0\r\n\r\n")}
        ]},
        {too_long, 200, [
            {"length over 64 MiB", with_length(integer_to_binary(64 * ?MIB + 1), ~"")},
            {"chunk over 64 MiB", chunked(~"4000001\r\n")},
            {"chunks over 64 MiB together", chunked(~"1\r\nx\r\n4000000\r\n")}
        ]},
        {headers_too_long, 200, [
            {"one long header", [?OK, ~"X: ", binary:copy(~"x", 70000), ~"\r\n\r\n"]},
            {"many headers", [
                ?OK,
                lists:duplicate(70, [~"X: ", binary:copy(~"x", 1000), ~"\r\n"]),
                with_rest(~"14", ?YES)
            ]},
            {"101 trailers", chunked([~"0\r\n", lists:duplicate(101, ~"X: y\r\n"), ~"\r\n"])},
            {"long line with the size of a chunk",
                chunked([~"1;", binary:copy(~"x", 5000), ~"\r\n"])},
            {"long trailer", chunked([~"0\r\nX: ", binary:copy(~"y", 5000), ~"\r\n\r\n"])}
        ]},
        {headers_too_long, none, [
            {"long first line", [~"HTTP/1.1 200 ", binary:copy(~"x", 70000), ~"\r\n\r\n"]}
        ]},
        {not_http, none, [
            {"another protocol", ~"SSH-2.0-Server\r\n"},
            {"HTML", ~"<html></html>\r\n\r\n"},
            {"a request", ~"GET / HTTP/1.1\r\n\r\n"},
            {"status that is no number", ~"HTTP/1.1 abc X\r\n\r\n"}
        ]},
        {not_http, 200, [
            {"header without a colon", [?OK, ~"Content-Length 14\r\n\r\n", ?YES]}
        ]},
        {bad_status, none, [
            {"status 0", [~"HTTP/1.1 0 X\r\n", with_rest(~"0", ~"")]},
            {"status 99", [~"HTTP/1.1 99 X\r\n", with_rest(~"0", ~"")]},
            {"status 2000", [~"HTTP/1.1 2000 X\r\n", with_rest(~"0", ~"")]}
        ]},
        {bad_status, 101, [{"another protocol from here on", ~"HTTP/1.1 101 X\r\n\r\n"}]},
        {bad_status, 600, [{"status 600", [~"HTTP/1.1 600 X\r\n", with_rest(~"0", ~"")]}]},
        {bad_status, 999, [{"status 999", [~"HTTP/1.1 999 X\r\n", with_rest(~"0", ~"")]}]}
    ].

an_error_status_counts_without_its_body_test_() ->
    [
        {Title, fun() ->
            run([[{raw, [~"HTTP/1.1 503 X\r\nRetry-After: 1\r\n", Rest]}, drop]], fun(Context) ->
                {close, {ok, Response}} = ask(connect(Context)),
                ?assertMatch(
                    #{status := 503, headers := #{~"retry-after" := ~"1"}, body := ~""}, Response
                )
            end)
        end}
     || {Title, Rest} <- [
            {"no length", ~"\r\n<html>"},
            {"two lengths", [with_header(~"1"), with_rest(~"2", ~"{}")]},
            {"unknown coding", ~"Transfer-Encoding: gzip\r\n\r\n"},
            {"broken chunk", ~"Transfer-Encoding: chunked\r\n\r\nxyz\r\n"},
            {"cut body", with_rest(~"10", ~"{")},
            {"cut chunk", ~"Transfer-Encoding: chunked\r\n\r\na\r\n{"}
        ]
    ].

cuts_a_long_text_of_an_error_test_() ->
    Long = binary:copy(~"x", ?MIB + 1),
    [
        {Title, fun() ->
            run([{raw, [~"HTTP/1.1 500 X\r\n", Rest]}], fun(Context) ->
                {close, {ok, #{status := 500, body := Body}}} = ask(connect(Context)),
                ?assertEqual(?MIB, byte_size(Body))
            end)
        end}
     || {Title, Rest} <- [
            {"with a length", with_rest(integer_to_binary(?MIB + 1), Long)},
            {"in chunks", [
                ~"Transfer-Encoding: chunked\r\n\r\n1\r\nx\r\n100001\r\n", Long, ~"\r\n0\r\n\r\n"
            ]}
        ]
    ].

reads_64_mib_test_() ->
    Body = binary:copy(~"0123456789abcdef", 4 * ?MIB),
    [
        {timeout, 30,
            {Title, fun() ->
                run([{raw, Bytes}], fun(Context) ->
                    {keep, {ok, #{body := Read}}} = ask(connect(Context), #{}, 20000),
                    ?assert(Read =:= Body)
                end)
            end}}
     || {Title, Bytes} <- [
            {"with a length", with_length(integer_to_binary(64 * ?MIB), Body)},
            {"in chunks", chunked([~"4000000\r\n", Body, ~"\r\n0\r\n\r\n"])}
        ]
    ].

%% Also the empty reply, which is a connection that closes.
a_cut_reply_is_no_reply_test_() ->
    [
        {timeout, 30,
            {Title, fun() ->
                Whole = iolist_to_binary(Bytes),
                Cuts = [binary:part(Whole, 0, Size) || Size <- lists:seq(0, byte_size(Whole) - 1)],
                run([[{raw, Cut}, drop] || Cut <- Cuts], fun(Context) ->
                    [
                        ?assertEqual({close, {error, {sent, closed}}}, ask(connect(Context)), Cut)
                     || Cut <- Cuts
                    ]
                end)
            end}}
     || {Title, Bytes} <- whole_replies()
    ].

whole_replies() ->
    [
        {"with a length", with_length(~"14", ?YES)},
        {"in chunks", chunked(~"7;x=1\r\n{\"allow\r\n7 \r\n\":true}\r\n0\r\nX: y\r\n\r\n")},
        {"after an informational reply", [
            ~"HTTP/1.1 100 Continue\r\n\r\n", with_length(~"14", ?YES)
        ]}
    ].

%% A failure shows the seed: rand:seed(exsss, Seed) gives the same input again.
random_changes_of_a_reply_never_raise_test_() ->
    {timeout, 60, fun() ->
        Seed = erlang:system_time(),
        _ = rand:seed(exsss, Seed),
        Replies = [iolist_to_binary(Bytes) || {_, Bytes} <- whole_replies()],
        run([], fun(Context) ->
            Wrong = [
                {Bytes, Result}
             || _ <- lists:seq(1, ?RANDOM_INPUTS),
                Bytes <- [changed(one_of(Replies), rand:uniform(4))],
                Result <- [answer_to(Bytes, Context)],
                not is_documented(Result)
            ],
            ?assertEqual({Seed, []}, {Seed, Wrong})
        end)
    end}.

answer_to(Bytes, #{stub := Stub} = Context) ->
    ok = permitio_stub:plan(Stub, [[{raw, Bytes}, drop]]),
    ask(connect(Context)).

%% `{sent, failed}` would be a crash that was caught.
is_documented({Next, {ok, #{status := Status, headers := Headers, body := Body}}}) ->
    lists:member(Next, [keep, close]) andalso Status >= 200 andalso Status < 600 andalso
        is_map(Headers) andalso is_binary(Body);
is_documented({close, {error, {sent, closed}}}) ->
    true;
is_documented({close, {error, {unreadable, Why, Status}}}) ->
    lists:keymember(Why, 1, unreadable()) andalso
        (Status =:= none orelse (Status >= 100 andalso Status < 1000));
is_documented(_) ->
    false.

changed(Text, 0) ->
    Text;
changed(Text, Times) ->
    At = rand:uniform(byte_size(Text) + 1) - 1,
    <<Before:At/binary, After/binary>> = Text,
    changed(change(rand:uniform(4), Before, After), Times - 1).

change(1, Before, _) -> Before;
change(2, Before, <<_, After/binary>>) -> <<Before/binary, After/binary>>;
change(3, Before, <<_, After/binary>>) -> <<Before/binary, (random_byte()), After/binary>>;
change(_, Before, After) -> <<Before/binary, (random_byte()), After/binary>>.

random_byte() ->
    one_of([$\r, $\n, $\s, $:, $,, $0, $9, $f, rand:uniform(256) - 1]).

one_of(Values) ->
    lists:nth(rand:uniform(length(Values)), Values).

%% Writing requests

writes_the_request_as_it_is_test() ->
    run([{reply, 200, #{}}], fun(#{stub := Stub} = Context) ->
        {keep, {ok, _}} = ask(connect(Context), #{
            method => ~"PATCH",
            target => ~"/v2/users/a%7Cb?page=1",
            headers => [{~"hOsT", ~"localhost"}, {~"Content-Length", ~"7"}],
            body => [~"{\"a\"", [$:, ~"1}"]]
        }),
        [#{head := Head, body := Body}] = permitio_stub:requests(Stub),
        ?assertEqual(
            <<"PATCH /v2/users/a%7Cb?page=1 HTTP/1.1\r\nAuthorization: Bearer ", ?KEY/binary,
                "\r\nhOsT: localhost\r\nContent-Length: 7">>,
            Head
        ),
        ?assertEqual(~"{\"a\":1}", Body)
    end).

sends_the_token_of_a_request_in_place_of_the_key_test() ->
    run([{reply, 200, #{}}, {reply, 200, #{}}], fun(#{stub := Stub} = Context) ->
        Connection = connect(Context),
        {keep, {ok, _}} = ask(Connection, #{token => permitio_hidden:wrap(~"token-1")}),
        {keep, {ok, _}} = ask(Connection),
        ?assertEqual(
            [[~"Bearer token-1"], [<<"Bearer ", ?KEY/binary>>]],
            [
                [Value || {~"Authorization", Value} <- Headers]
             || #{headers := Headers} <- permitio_stub:requests(Stub)
            ]
        )
    end).

%% The time limit

one_time_limit_holds_for_every_part_of_a_reply_test_() ->
    Drip = fun(Data) -> lists:append(lists:duplicate(500, [{raw, Data}, {stall, 10}])) end,
    [
        {timeout, 10,
            {Title, fun() ->
                run([Step], fun(#{stub := Stub} = Context) ->
                    ends_in_time(Context, #{}),
                    ?assertEqual(1, length(permitio_stub:requests(Stub)))
                end)
            end}}
     || {Title, Step} <- [
            {"no reply", {stall, 5000}},
            {"half a head", [{raw, [?OK, ~"Content-Le"]}, {stall, 5000}]},
            {"half a body", [{raw, with_length(~"14", ~"{\"allow\":")}, {stall, 5000}]},
            {"half a chunk", [{raw, chunked(~"e\r\n{\"allow\"")}, {stall, 5000}]},
            {"half a body of an error", [
                {raw, [~"HTTP/1.1 503 X\r\n", with_rest(~"14", ~"{")]}, {stall, 5000}
            ]},
            {"one header after the other", [{raw, ?OK} | Drip(~"X: y\r\n")]},
            {"one byte of the body after the other", [
                {raw, with_length(~"1000", ~"")} | Drip(~" ")
            ]},
            {"one trailer after the other", [{raw, chunked(~"0\r\n")} | Drip(~"X: y\r\n")]},
            {"informational replies without an end", Drip(~"HTTP/1.1 100 Continue\r\n\r\n")}
        ]
    ].

%% The body is too long for the buffers of a socket that nobody reads.
one_time_limit_holds_before_the_reply_test_() ->
    [
        {timeout, 10,
            {Title, fun() ->
                run(Kind, [], fun(#{endpoint := Endpoint} = Context) ->
                    Port = silent_server(5000),
                    ends_in_time(Context#{endpoint := maps:merge(Endpoint, Changes(Port))}, #{
                        body => binary:copy(~"x", 32 * ?MIB)
                    })
                end)
            end}}
     || {Title, Kind, Changes} <- [
            {"a server that does not read", tcp, fun(Port) -> #{port => Port} end},
            {"a server that does not answer the TLS handshake", tls, fun(Port) ->
                #{port => Port}
            end},
            {"a proxy", tls, fun(Port) -> #{proxy => {{127, 0, 0, 1}, Port}} end}
        ]
    ].

ends_in_time(Context, Request) ->
    Connection = connect(Context),
    {Ms, Result} = timer:tc(fun() -> ask(Connection, Request, 200) end, millisecond),
    ?assertEqual({close, {error, timeout}}, Result),
    ?assert(Ms >= 199, Ms),
    ?assert(Ms < 2000, Ms),
    wait_until(fun() -> not is_process_alive(Connection) end).

a_call_whose_time_is_over_ends_at_once_test() ->
    run([], fun(#{stub := Stub} = Context) ->
        ?assertEqual({close, {error, timeout}}, ask(connect(Context), #{}, -1)),
        ?assertEqual([], permitio_stub:requests(Stub))
    end).

%% The reply and the end of the time come at the same moment.
a_late_reply_never_reaches_the_caller_test_() ->
    {timeout, 30, fun() ->
        run(fun(_) -> [{stall, 3}, {reply, 200, #{}}] end, fun(Context) ->
            Kinds = [
                case ask(connect(Context), #{}, 2 + N rem 4) of
                    {keep, {ok, _}} -> in_time;
                    {close, {error, Failure}} -> Failure
                end
             || N <- lists:seq(1, 200)
            ],
            ?assertEqual([], [Kind || Kind <- Kinds, Kind =/= in_time, Kind =/= timeout]),
            timer:sleep(20)
        end)
    end}.

%% Lost connections. The transport never sends a request again.

a_lost_connection_costs_one_request_test_() ->
    [
        {Title, fun() ->
            run([Step], fun(#{stub := Stub} = Context) ->
                ?assertEqual({close, {error, {sent, closed}}}, ask(connect(Context))),
                ?assertEqual(1, length(permitio_stub:requests(Stub)))
            end)
        end}
     || {Title, Step} <- [{"no reply", drop}, {"cut reply", cut}]
    ].

a_kept_connection_that_is_lost_costs_one_request_test_() ->
    [
        {atom_to_list(Kind), fun() ->
            run(Kind, [{reply, 200, #{}}, drop], fun(#{stub := Stub} = Context) ->
                Connection = connect(Context),
                {keep, {ok, _}} = ask(Connection),
                ?assertEqual({close, {error, {sent, closed}}}, ask(Connection)),
                ?assertEqual(2, length(permitio_stub:requests(Stub))),
                ?assertEqual(1, permitio_stub:connections(Stub))
            end)
        end}
     || Kind <- [tcp, tls]
    ].

%% Kept connections

one_connection_serves_many_calls_test_() ->
    [
        {atom_to_list(Kind), fun() ->
            run(Kind, fun echo/1, fun(#{stub := Stub} = Context) ->
                Connection = connect(Context),
                [
                    ?assertMatch({keep, {ok, #{body := Text}}}, ask_with_body(Connection, Text))
                 || N <- lists:seq(1, 100), Text <- [integer_to_binary(N)]
                ],
                ?assertEqual(1, permitio_stub:connections(Stub))
            end)
        end}
     || Kind <- [tcp, tls]
    ].

each_caller_gets_the_answer_to_its_own_request_test() ->
    run(fun echo/1, fun(#{stub := Stub} = Context) ->
        Test = self(),
        Callers = [
            spawn_link(fun() ->
                Texts = [<<N:32, Call:32>> || Call <- lists:seq(1, 20)],
                Answers = [
                    Text =:= Body
                 || Text <- Texts,
                    {keep, {ok, #{body := Body}}} <- [ask_with_body(Connection, Text)]
                ],
                Test ! {self(), Answers}
            end)
         || N <- lists:seq(1, 50), Connection <- [connect(Context)]
        ],
        [
            receive
                {Caller, Answers} -> ?assertEqual(lists:duplicate(20, true), Answers)
            end
         || Caller <- Callers
        ],
        ?assertEqual(50, permitio_stub:connections(Stub))
    end).

echo(#{body := Body}) ->
    {reply, 200, [], Body}.

ask_with_body(Connection, Body) ->
    Length = integer_to_binary(byte_size(Body)),
    ask(Connection, #{headers => [{~"Content-Length", Length}], body => Body}).

%% `gone` says that nothing was sent.
a_connection_that_the_server_closed_is_gone_test_() ->
    [
        {atom_to_list(Kind), fun() ->
            run(Kind, fun(_) -> [{reply, 200, #{}}, drop] end, fun(#{stub := Stub} = Context) ->
                Connections = [connect(Context) || _ <- lists:seq(1, 20)],
                [?assertMatch({keep, {ok, _}}, ask(Connection)) || Connection <- Connections],
                wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end),
                timer:sleep(20),
                [
                    ?assertEqual({close, {error, gone}}, ask(Connection))
                 || Connection <- Connections
                ],
                ?assertEqual(20, length(permitio_stub:requests(Stub)))
            end)
        end}
     || Kind <- [tcp, tls]
    ].

%% The reply that nobody asked for would else be the answer to the next request.
a_connection_with_a_reply_too_many_is_gone_test_() ->
    No = with_length(~"15", ?NO),
    Yes = with_length(~"14", ?YES),
    [
        {timeout, 30,
            {lists:concat([Kind, ", ", Title]), fun() ->
                run(Kind, fun(_) -> Step end, fun(#{stub := Stub} = Context) ->
                    [
                        begin
                            Connection = connect(Context),
                            ?assertMatch({keep, {ok, #{body := ?NO}}}, ask(Connection)),
                            timer:sleep(Wait),
                            ?assertEqual({close, {error, gone}}, ask(Connection))
                        end
                     || _ <- lists:seq(1, 50)
                    ],
                    ?assertEqual(50, length(permitio_stub:requests(Stub)))
                end)
            end}}
     || Kind <- [tcp, tls],
        {Title, Step, Wait} <- [
            {"in one piece", {raw, [No, Yes]}, 0},
            {"in two pieces", [{raw, No}, {raw, Yes}], 10},
            {"half of it", {raw, [No, ~"H"]}, 0}
        ]
    ].

a_connection_that_nobody_uses_ends_test_() ->
    [
        {Title, fun() ->
            run(Plan, fun(#{stub := Stub, endpoint := Endpoint} = Context) ->
                Connection = connect(Context#{endpoint := Endpoint#{idle => 50}}),
                [?assertMatch({keep, {ok, _}}, ask(Connection)) || _ <- Plan],
                ?assertEqual({shutdown, unused}, end_of(Context, Connection)),
                wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end),
                ?assertEqual({close, {error, gone}}, ask(Connection)),
                ?assertEqual(length(Plan), permitio_stub:connections(Stub))
            end)
        end}
     || {Title, Plan} <- [{"after a call", [{reply, 200, #{}}]}, {"without a call", []}]
    ].

%% The end of a connection

a_stop_of_the_client_ends_the_call_test_() ->
    [
        {Title, fun() ->
            run([{stall, 5000}], fun(#{stub := Stub} = Context) ->
                Connection = connect(Context),
                _ = spawn_link(fun() ->
                    wait_until(fun() -> permitio_stub:requests(Stub) =/= [] end),
                    exit(Connection, Reason)
                end),
                ?assertEqual({close, {error, {sent, Expected}}}, ask(Connection)),
                wait_until(fun() -> permitio_stub:open_connections(Stub) =:= 0 end)
            end)
        end}
     || {Title, Reason, Expected} <- [
            {"stopped", {shutdown, stopped}, stopped}, {"killed", kill, failed}
        ]
    ].

a_connection_ends_with_its_owner_test() ->
    run([], fun(#{owner := Owner} = Context) ->
        Connection = connect(Context),
        true = unlink(Owner),
        exit(Owner, kill),
        wait_until(fun() -> not is_process_alive(Connection) end),
        ?assertEqual({close, {error, gone}}, ask(Connection))
    end).

%% The bytes that a socket still has to send keep it open, also without its owner. The server does
%% not read them, and does not close the connection. TLS waits up to 10 seconds for it.
a_request_that_nobody_reads_leaves_no_socket_test_() ->
    [
        {timeout, 30,
            {Title, fun() ->
                run(Kind, [], fun(#{endpoint := #{port := Port}} = Context) ->
                    Deaf = Server(Port),
                    Connection = connect(Context, #{port => Deaf}),
                    Test = self(),
                    Body = binary:copy(~"x", 32 * ?MIB),
                    _ = spawn_link(fun() ->
                        Test ! {answer, ask(Connection, #{body => Body}, Limit)}
                    end),
                    wait_until(fun() -> sockets_to(Deaf) =/= [] end),
                    [Socket] = sockets_to(Deaf),
                    End(Connection),
                    receive
                        {answer, Answer} -> ?assertEqual({close, Expected}, Answer)
                    end,
                    wait_until(fun() -> not lists:member(Socket, erlang:ports()) end, Tries)
                end)
            end}}
     || {Title, Kind, Server, Limit, End, Expected, Tries} <- [
            {"at the time limit", tcp, fun(_) -> silent_server(20000) end, 300, fun(_) -> ok end,
                {error, timeout}, 400},
            {"at a stop", tcp, fun(_) -> silent_server(20000) end, 15000,
                fun(Connection) ->
                    timer:sleep(200),
                    exit(Connection, {shutdown, stopped})
                end,
                {error, {sent, stopped}}, 400},
            {"after an early answer", tcp,
                fun(_) -> server_that_answers_early(~"Connection: close\r\n") end, 15000,
                fun(_) -> ok end, too_large(#{~"connection" => ~"close"}), 400},
            {"after an early answer that keeps the connection", tcp,
                fun(_) -> server_that_answers_early(~"") end, 15000, fun(_) -> ok end,
                too_large(#{}), 400},
            {"at the time limit, over TLS", tls, fun server_that_reads_a_handshake/1, 1000,
                fun(_) -> ok end, {error, timeout}, 2400}
        ]
    ].

%% The sockets of a VM with this setting do not tell how much they still have to send.
keeps_a_connection_in_a_vm_with_other_sockets_test_() ->
    {timeout, 30, fun() ->
        Settings = ["-kernel", "inet_backend", "socket", "-pa" | code:get_path()],
        {ok, Peer, _} = peer:start_link(#{connection => standard_io, args => Settings}),
        try
            Ask = fun() ->
                {Stub, Url} = permitio_stub:start(),
                ok = permitio_stub:plan(Stub, [{reply, 200, #{}}]),
                ask(permitio_http:start_link(endpoint(Url, none)))
            end,
            ?assertMatch({keep, {ok, _}}, peer:call(Peer, erlang, apply, [Ask, []], 20000))
        after
            ok = peer:stop(Peer)
        end
    end}.

server_that_answers_early(Header) ->
    server(fun(Socket) ->
        timer:sleep(200),
        ok = gen_tcp:send(Socket, [~"HTTP/1.1 413 X\r\n", Header, with_rest(~"0", ~"")]),
        timer:sleep(20000)
    end).

too_large(Headers) ->
    {ok, #{status => 413, body => ~"", headers => Headers#{~"content-length" => ~"0"}}}.

sockets_to(Port) ->
    [
        Socket
     || Socket <- erlang:ports(),
        erlang:port_info(Socket, name) =:= {name, "tcp_inet"},
        inet:peername(Socket) =:= {ok, {{127, 0, 0, 1}, Port}}
    ].

%% Passes on what a handshake needs, and then reads nothing more.
server_that_reads_a_handshake(Port) ->
    server(fun(Client) ->
        {ok, Server} = gen_tcp:connect({127, 0, 0, 1}, Port, [binary, {active, false}]),
        pass_on(Client, Server, 16384)
    end).

pass_on(Client, Server, Left) when Left > 0 ->
    ok = inet:setopts(Client, [{active, once}]),
    ok = inet:setopts(Server, [{active, once}]),
    receive
        {tcp, Client, Data} ->
            ok = gen_tcp:send(Server, Data),
            pass_on(Client, Server, Left - byte_size(Data));
        {tcp, Server, Data} ->
            ok = gen_tcp:send(Client, Data),
            pass_on(Client, Server, Left)
    end;
pass_on(_, _, _) ->
    timer:sleep(20000).

%% With `show_econnreset`, a reset is not a normal end.
ends_a_connection_without_a_reset_test_() ->
    [
        {Title, fun() ->
            run([], fun(Context) ->
                Test = self(),
                Port = server(fun(Socket) ->
                    ok = inet:setopts(Socket, [{show_econnreset, true}]),
                    {ok, _} = gen_tcp:recv(Socket, 0),
                    ok = gen_tcp:send(Socket, [?OK, Header, with_rest(~"14", ?YES)]),
                    Test ! {ended, gen_tcp:recv(Socket, 0, 4000)}
                end),
                Connection = connect(Context, #{port => Port, idle => Idle}),
                ?assertMatch({_, {ok, #{body := ?YES}}}, ask(Connection)),
                End(Connection),
                receive
                    {ended, Result} -> ?assertEqual({error, closed}, Result)
                end
            end)
        end}
     || {Title, Header, Idle, End} <- [
            {"that nobody uses", ~"", 50, fun(_) -> ok end},
            {"at a stop", ~"", 30000, fun(Connection) ->
                timer:sleep(20),
                exit(Connection, {shutdown, stopped})
            end},
            {"that the server wants to close", ~"Connection: close\r\n", 30000, fun(_) -> ok end}
        ]
    ].

%% Secrets. `run/3` also fails if the logger got any event.

a_request_that_cannot_be_written_shows_nothing_test_() ->
    [
        {lists:concat([Kind, ", ", Title]), fun() ->
            run(Kind, [], fun(#{stub := Stub} = Context) ->
                Connection = connect(Context),
                ?assertEqual({close, {error, {sent, failed}}}, ask(Connection, Request)),
                ?assertEqual({shutdown, unused}, end_of(Context, Connection)),
                ?assertEqual([], permitio_stub:requests(Stub))
            end)
        end}
     || Kind <- [tcp, tls],
        {Title, Request} <- [
            {"body", #{body => [~"{}", not_a_text]}},
            {"header", #{headers => [{~"Host", not_a_text}]}},
            {"credential", #{token => fun() -> error(?KEY) end}},
            {"no headers", #{headers => none}}
        ]
    ].

a_trace_of_the_caller_does_not_show_the_credential_test() ->
    run(fun(_) -> {reply, 200, #{}} end, fun(Context) ->
        Connection = connect(Context),
        Token = permitio_hidden:wrap(<<?KEY/binary, "-token">>),
        Seen = traced(fun() ->
            {keep, {ok, _}} = ask(Connection),
            {keep, {ok, _}} = ask(Connection, #{token => Token})
        end),
        ?assert(length(Seen) >= 8, Seen),
        ?assertNot(shows_the_key(Seen))
    end).

%% Every call of the two modules and every message of a process that runs Fun.
traced(Fun) ->
    Tracer = spawn_link(fun() -> collect([]) end),
    {Caller, Monitor} = spawn_monitor(fun() ->
        receive
            go -> Fun()
        end
    end),
    Modules = [permitio_http, permitio_hidden],
    Pattern = fun(Match) ->
        lists:foreach(
            fun(Module) -> erlang:trace_pattern({Module, '_', '_'}, Match, [local]) end, Modules
        )
    end,
    1 = erlang:trace(Caller, true, [call, send, 'receive', {tracer, Tracer}]),
    ok = Pattern([{'_', [], [{return_trace}]}]),
    Caller ! go,
    receive
        {'DOWN', Monitor, process, Caller, Reason} -> ?assertEqual(normal, Reason)
    end,
    ok = Pattern(false),
    Delivered = erlang:trace_delivered(all),
    receive
        {trace_delivered, all, Delivered} -> ok
    end,
    Tracer ! {seen, self()},
    receive
        {Tracer, Seen} -> Seen
    end.

collect(Seen) ->
    receive
        {seen, From} -> From ! {self(), Seen};
        Event -> collect([Event | Seen])
    end.

a_look_at_a_connection_does_not_show_the_credential_test() ->
    run([{stall, 5000}], fun(#{stub := Stub} = Context) ->
        Connection = connect(Context),
        _ = spawn(fun() -> ask(Connection) end),
        wait_until(fun() -> permitio_stub:requests(Stub) =/= [] end),
        Connection ! ~"a message that waits",
        ?assertEqual(
            [{messages, []}, {dictionary, []}, {backtrace, <<>>}, {label, permitio_connection}],
            process_info(Connection, [messages, dictionary, backtrace, label])
        )
    end).

shows_the_key(Term) ->
    Printed = io_lib:format("~tp", [Term]),
    string:find(Printed, "FAKEFAKE") =/= nomatch.

%% TLS

accepts_a_certificate_for_the_host_test_() ->
    [
        {Title, fun() ->
            run({tls, Names}, [{reply, 200, #{}}], fun(#{stub := Stub} = Context) ->
                ?assertMatch({keep, {ok, _}}, ask(connect(Context, #{host => Host}))),
                [#{server_name := Asked}] = permitio_stub:requests(Stub),
                ?assertEqual(ServerName, Asked)
            end)
        end}
     || {Title, Names, Host, ServerName} <- [
            {"name", ["localhost"], "localhost", "localhost"},
            {"one of several names", ["example.com", "localhost"], "localhost", "localhost"},
            {"address", [{127, 0, 0, 1}], {127, 0, 0, 1}, none}
        ]
    ].

refuses_a_certificate_for_another_host_test_() ->
    [
        {Title, fun() ->
            run({tls, Names}, [], fun(Context) ->
                refused_by_tls(Context, connect(Context, #{host => Host}))
            end)
        end}
     || {Title, Names, Host} <- [
            {"another name", ["elsewhere.example.com"], "localhost"},
            {"an address for a name", [{127, 0, 0, 1}], "localhost"},
            {"a name for an address", ["localhost"], {127, 0, 0, 1}},
            {"another address", [{127, 0, 0, 2}], {127, 0, 0, 1}}
        ]
    ].

compares_a_name_with_a_certificate_for_a_domain_test_() ->
    [
        {Host, fun() ->
            with_name(Host, [{127, 0, 0, 1}], fun() ->
                run({tls, ["*.example.com"]}, Plan, fun(Context) ->
                    Check(Context, connect(Context, #{host => Host}))
                end)
            end)
        end}
     || {Host, Plan, Check} <- [
            {"pdp.example.com", [{reply, 200, #{}}], fun(_, Connection) ->
                ?assertMatch({keep, {ok, _}}, ask(Connection))
            end},
            {"example.com", [], fun refused_by_tls/2},
            {"a.pdp.example.com", [], fun refused_by_tls/2}
        ]
    ].

refuses_a_certificate_of_an_unknown_authority_test() ->
    {Other, _} = permitio_stub:start(tls),
    Tls = [{cacerts, [permitio_stub:ca(Other)]}],
    ok = permitio_stub:stop(Other),
    run(tls, [], fun(Context) ->
        refused_by_tls(Context, connect(Context, #{tls => Tls}))
    end).

%% The name of the alert depends on the version of OTP.
refused_by_tls(#{stub := Stub}, Connection) ->
    {close, {error, {not_sent, Alert}}} = ask(Connection),
    ?assert(lists:member(Alert, [handshake_failure, bad_certificate, unknown_ca]), Alert),
    ?assertEqual(1, permitio_stub:connections(Stub)),
    ?assertEqual([], permitio_stub:requests(Stub)).

a_handshake_that_fails_sends_nothing_test_() ->
    [
        {Title, fun() ->
            run(tls, [], fun(Context) ->
                Connection = connect(Context, #{port => server(Serve)}),
                {close, {error, {not_sent, Reason}}} = ask(Connection),
                ?assert(lists:member(Reason, Reasons), Reason)
            end)
        end}
     || {Title, Serve, Reasons} <- [
            {"with a server without TLS",
                fun(Socket) ->
                    {ok, _} = gen_tcp:recv(Socket, 0),
                    ok = gen_tcp:send(Socket, ~"HTTP/1.1 400 Bad Request\r\n\r\n")
                end,
                [unexpected_message, record_overflow, protocol_version, tls_failed]},
            {"with a server that closes the connection", fun(_) -> ok end, [closed]}
        ]
    ].

%% The two kinds of socket report a line that is too long in different ways.
reads_over_tls_as_without_it_test_() ->
    [
        {Title, fun() ->
            run(tls, [{raw, Bytes}], fun(Context) ->
                ?assertEqual(
                    {close, {error, {unreadable, Why, Status}}}, ask(connect(Context))
                )
            end)
        end}
     || {Why, Status, Rows} <- unreadable(),
        lists:member(Why, [headers_too_long, bad_chunk, not_http]),
        {Title, Bytes} <- Rows
    ].

%% A proxy

a_proxy_sees_only_the_name_of_the_server_test() ->
    run(tls, [{reply, 200, #{}}, {reply, 200, #{}}], fun(#{endpoint := Endpoint} = Context) ->
        through_a_proxy(Context, [tunnel], fun(Proxy, Connection) ->
            ?assertMatch({keep, {ok, _}}, ask(Connection)),
            ?assertMatch({keep, {ok, _}}, ask(Connection)),
            #{port := Port} = Endpoint,
            Server = <<"localhost:", (integer_to_binary(Port))/binary>>,
            ?assertEqual(
                [<<"CONNECT ", Server/binary, " HTTP/1.1\r\nHost: ", Server/binary>>],
                [Head || #{head := Head} <- permitio_stub:requests(Proxy)]
            ),
            Tunneled = permitio_stub:tunneled(Proxy),
            ?assert(byte_size(Tunneled) > 200),
            ?assertEqual(nomatch, binary:match(Tunneled, ~"FAKEFAKE"))
        end)
    end).

checks_the_certificate_of_the_server_behind_a_proxy_test_() ->
    Names = ["elsewhere.example.com", {127, 0, 0, 1}],
    [
        {Host, fun() ->
            run({tls, Names}, [], fun(#{endpoint := Endpoint} = Context) ->
                Other = Context#{endpoint := Endpoint#{host := Host}},
                through_a_proxy(Other, [tunnel], fun(_, Connection) ->
                    refused_by_tls(Context, Connection)
                end)
            end)
        end}
     || Host <- ["localhost", "localhost."]
    ].

%% Through a proxy, because not every system finds an address for this name with the dot.
accepts_a_host_with_a_final_dot_test() ->
    run(tls, [{reply, 200, #{}}], fun(#{stub := Stub, endpoint := Endpoint} = Context) ->
        Dotted = Context#{endpoint := Endpoint#{host := "localhost."}},
        through_a_proxy(Dotted, [tunnel], fun(Proxy, Connection) ->
            ?assertMatch({keep, {ok, _}}, ask(Connection)),
            ?assertMatch([#{server_name := "localhost"}], permitio_stub:requests(Stub)),
            ?assertMatch(
                [#{target := <<"localhost.:", _/binary>>}], permitio_stub:requests(Proxy)
            )
        end)
    end).

a_proxy_that_does_not_connect_gets_no_request_test_() ->
    [
        {Title, fun() ->
            run(tls, [], fun(#{stub := Stub} = Context) ->
                through_a_proxy(Context, [Step], fun(Proxy, Connection) ->
                    ?assertEqual({close, {error, {not_sent, Reason}}}, ask(Connection)),
                    ?assertEqual(1, length(permitio_stub:requests(Proxy))),
                    ?assertEqual(~"", permitio_stub:tunneled(Proxy)),
                    ?assertEqual(0, permitio_stub:connections(Stub))
                end)
            end)
        end}
     || {Title, Step, Reason} <- [
            {"it wants a login", {reply, 407, [], ~""}, proxy_wants_a_login},
            {"it refuses", {reply, 502, [], ~"no"}, proxy_refused},
            {"it redirects", {reply, 302, [{~"Location", ~"http://127.0.0.1:1/"}], ~""},
                proxy_refused},
            {"it is no proxy", {raw, ~"SSH-2.0-Server\r\n"}, proxy_refused},
            {"its headers are too long",
                {raw, [?OK, ~"X: ", binary:copy(~"x", 70000), ~"\r\n\r\n"]}, proxy_refused},
            {"it closes the connection", drop, closed}
        ]
    ].

through_a_proxy(#{endpoint := Endpoint} = Context, Plan, Fun) ->
    {Proxy, Url} = permitio_stub:start(),
    ok = permitio_stub:plan(Proxy, Plan),
    #{port := Port} = uri_string:parse(Url),
    try
        Address = {{127, 0, 0, 1}, Port},
        Fun(Proxy, connect(Context#{endpoint := Endpoint#{proxy => Address}}))
    after
        permitio_stub:stop(Proxy)
    end.

%% Addresses

connects_to_an_ipv6_address_test() ->
    run(inet6, [{reply, 200, #{}}], fun(#{endpoint := Endpoint} = Context) ->
        ?assertMatch(#{host := {0, 0, 0, 0, 0, 0, 0, 1}}, Endpoint),
        ?assertMatch({keep, {ok, _}}, ask(connect(Context)))
    end).

%% Not every system has a second address for `localhost`, so the test makes a name with two.
tries_the_second_address_of_a_name_test() ->
    Name = "two-addresses.test",
    with_name(Name, [{127, 0, 0, 1}, {0, 0, 0, 0, 0, 0, 0, 1}], fun() ->
        run(inet6, [{reply, 200, #{}}], fun(Context) ->
            ?assertMatch({keep, {ok, _}}, ask(connect(Context, #{host => Name})))
        end)
    end).

a_server_that_does_not_listen_gets_nothing_test_() ->
    [
        {Title, fun() ->
            run([], fun(#{stub := Stub} = Context) ->
                {ok, Listener} = gen_tcp:listen(0, [{ip, {127, 0, 0, 1}}]),
                {ok, Port} = inet:port(Listener),
                ok = gen_tcp:close(Listener),
                Connection = connect(Context, Changes(Port)),
                ?assertEqual({close, {error, {not_sent, econnrefused}}}, ask(Connection)),
                ?assertEqual({shutdown, unused}, end_of(Context, Connection)),
                ?assertEqual(0, permitio_stub:connections(Stub))
            end)
        end}
     || {Title, Changes} <- [
            {"address", fun(Port) -> #{port => Port} end},
            {"name", fun(Port) -> #{host => "localhost", port => Port} end},
            {"proxy", fun(Port) ->
                #{scheme => https, host => "localhost", proxy => {"localhost", Port}}
            end}
        ]
    ].

%% Helpers

run(Plan, Fun) ->
    run(tcp, Plan, Fun).

%% Fails also if a planned step was not taken, if the logger got an event, or if a message is left
%% in the mailbox of the caller.
run(Kind, Plan, Fun) ->
    {Stub, Url} = permitio_stub:start(Kind),
    ok = permitio_stub:plan(Stub, Plan),
    Owner = spawn_link(fun() ->
        _ = process_flag(trap_exit, true),
        own(#{})
    end),
    Events = ets:new(events, [public, bag]),
    ok = logger:add_handler(?MODULE, ?MODULE, #{config => Events}),
    try
        _ = Fun(#{stub => Stub, owner => Owner, endpoint => endpoint(Url, permitio_stub:ca(Stub))}),
        Left = permitio_stub:planned(Stub),
        ?assert(is_function(Left) orelse Left =:= [], Left),
        ?assertEqual([], ets:tab2list(Events)),
        ?assertEqual({messages, []}, process_info(self(), messages))
    after
        ok = logger:remove_handler(?MODULE),
        true = unlink(Owner),
        exit(Owner, kill),
        ok = permitio_stub:stop(Stub)
    end.

log(Event, #{config := Events}) ->
    ets:insert(Events, {Event}).

%% The VM has the name in its own table, so it works on every system.
with_name(Name, Addresses, Fun) ->
    Lookup = inet_db:res_option(lookup),
    [ok = inet_db:add_host(Address, [Name]) || Address <- Addresses],
    ok = inet_db:set_lookup([file]),
    try
        Fun()
    after
        ok = inet_db:set_lookup(Lookup),
        [ok = inet_db:del_host(Address) || Address <- Addresses]
    end.

endpoint(Url, Ca) ->
    #{scheme := Scheme, host := Name, port := Port} = uri_string:parse(Url),
    Host =
        case inet:parse_address(binary_to_list(Name)) of
            {ok, Ip} -> Ip;
            {error, einval} -> binary_to_list(Name)
        end,
    Endpoint = #{host => Host, port => Port, key => permitio_hidden:wrap(?KEY)},
    case Scheme of
        ~"http" -> Endpoint#{scheme => http, tls => []};
        ~"https" -> Endpoint#{scheme => https, tls => [{cacerts, [Ca]}]}
    end.

%% The owner of the connections stands for the client process.
own(Ended) ->
    receive
        {start, From, Endpoint} ->
            From ! {self(), permitio_http:start_link(Endpoint)},
            own(Ended);
        {'EXIT', Connection, Reason} ->
            own(Ended#{Connection => Reason});
        {ended, From, Connection} when is_map_key(Connection, Ended) ->
            From ! {self(), map_get(Connection, Ended)},
            own(Ended)
    end.

connect(Context) ->
    connect(Context, #{}).

connect(#{owner := Owner, endpoint := Endpoint}, Changes) ->
    ask_the_owner(Owner, {start, self(), maps:merge(Endpoint, Changes)}).

end_of(#{owner := Owner}, Connection) ->
    ask_the_owner(Owner, {ended, self(), Connection}).

ask_the_owner(Owner, Question) ->
    Owner ! Question,
    receive
        {Owner, Answer} -> Answer
    after 5000 -> error({no_answer, Question})
    end.

ask(Connection) ->
    ask(Connection, #{}).

ask(Connection, Changes) ->
    ask(Connection, Changes, 4000).

ask(Connection, Changes, Limit) ->
    Request = #{
        method => ~"POST",
        target => ~"/allowed",
        headers => [{~"Host", ~"localhost"}, {~"Content-Length", ~"2"}],
        body => ~"{}"
    },
    Deadline = erlang:monotonic_time(millisecond) + Limit,
    permitio_http:request(Connection, maps:merge(Request, Changes), Deadline).

wait_until(Check) ->
    wait_until(Check, 400).

wait_until(Check, 0) ->
    error({still_false, Check});
wait_until(Check, Times) ->
    case Check() of
        true ->
            ok;
        false ->
            timer:sleep(5),
            wait_until(Check, Times - 1)
    end.

%% A server that accepts a connection and then does nothing.
silent_server(Ms) ->
    server(fun(_) -> timer:sleep(Ms) end).

server(Serve) ->
    {ok, Listener} = gen_tcp:listen(0, [binary, {active, false}, {ip, {127, 0, 0, 1}}]),
    {ok, Port} = inet:port(Listener),
    Server = spawn_link(fun() ->
        {ok, Socket} = gen_tcp:accept(Listener),
        Serve(Socket)
    end),
    ok = gen_tcp:controlling_process(Listener, Server),
    Port.

%% Parts of a reply

with_length(Length, Body) ->
    [?OK, with_rest(Length, Body)].

with_rest(Length, Body) ->
    [with_header(Length), ~"\r\n", Body].

with_header(Length) ->
    [~"Content-Length: ", Length, ~"\r\n"].

chunked(Chunks) ->
    [?OK, ~"Transfer-Encoding: chunked\r\n\r\n", Chunks].
