-module(permitio_http).
-moduledoc false.
%% One process for each connection. It sends one request at a time for the process that asks.

-export([start_link/1, request/3]).
-export([init/1]).
-export_type([endpoint/0, request/0, response/0, failure/0, next/0]).

-type endpoint() :: #{
    scheme := http | https,
    host := string() | inet:ip_address(),
    port := inet:port_number(),
    key := permitio_hidden:hidden(binary()),
    tls := [ssl:tls_client_option()],
    proxy => {string() | inet:ip_address(), inet:port_number()},
    %% How long a connection that nobody uses stays, in milliseconds. The tests set a shorter time.
    idle => non_neg_integer(),
    _ => _
}.
-type request() :: #{
    method := binary(),
    target := binary(),
    headers := [{binary(), binary()}],
    %% The credential in place of the API key, which the connection knows.
    token => permitio_hidden:hidden(binary()),
    body := iodata()
}.
-type response() :: #{status := 200..599, headers := #{binary() => binary()}, body := binary()}.

%% `gone`: this kept connection was closed before the call. Take another one.
%% `not_sent`: the server got nothing of the request.
%% `sent`: the server may have got the request.
%% `unreadable`: a reply came and cannot be read, with its status if that was clear.
-type failure() ::
    gone
    | timeout
    | {not_sent | sent, atom()}
    | {unreadable, atom(), 100..999 | none}.
%% Whether the connection can take another request.
-type next() :: keep | close.
-type socket() :: {gen_tcp, gen_tcp:socket()} | {ssl, ssl:sslsocket()}.

-define(MAX_HEAD, 65536).
-define(MAX_BODY, 67108864).
-define(MAX_ERROR_BODY, 1048576).
-define(PIECE, 1048576).
-define(MAX_SIZE_LINE, 4096).
-define(MAX_TRAILERS, 100).
-define(IDLE, 30000).
%% During a call. Without it, what is still to be sent keeps the socket open after its owner ended,
%% for as long as the server does not read it.
-define(END_AT_ONCE, {linger, {true, 0}}).
%% Between two calls. The server sees the end of the connection and not a reset.
-define(NORMAL_END, {linger, {false, 0}}).

%% The process that calls this owns the connection.
-spec start_link(endpoint()) -> pid().
start_link(Endpoint) ->
    proc_lib:spawn_link(?MODULE, init, [Endpoint]).

-spec init(endpoint()) -> no_return().
init(Endpoint) ->
    _ = process_flag(sensitive, true),
    ok = proc_lib:set_label(permitio_connection),
    %% No reason and no stack: they could hold the request.
    Reason =
        try
            first(Endpoint)
        catch
            _:_ -> failed
        end,
    exit({shutdown, Reason}).

%% After `keep` the caller gives the connection back to its owner.
-spec request(pid(), request(), Deadline :: integer()) ->
    {next(), {ok, response()} | {error, failure()}}.
request(Connection, Request, Deadline) ->
    Alias = monitor(process, Connection, [{alias, reply_demonitor}]),
    Connection ! {request, Alias, Request, Deadline},
    receive
        {Alias, Next, Answer} -> {Next, Answer};
        {'DOWN', Alias, process, _, noproc} -> {close, {error, gone}};
        {'DOWN', Alias, process, _, {shutdown, unused}} -> {close, {error, gone}};
        {'DOWN', Alias, process, _, {shutdown, stopped}} -> {close, {error, {sent, stopped}}};
        {'DOWN', Alias, process, _, _} -> {close, {error, {sent, failed}}}
    after left(Deadline) ->
        exit(Connection, kill),
        demonitor(Alias, [flush]),
        receive
            {Alias, _, _} -> ok
        after 0 -> ok
        end,
        {close, {error, timeout}}
    end.

%% The life of a connection. Each function returns the reason of its end.

first(Endpoint) ->
    receive
        {request, ReplyTo, Request, Deadline} ->
            case safely(fun() -> connect(Endpoint, Deadline) end) of
                {ok, Socket} -> exchange(Socket, Endpoint, ReplyTo, Request, Deadline);
                {error, timeout} -> refuse(ReplyTo, timeout);
                {error, Reason} -> refuse(ReplyTo, {not_sent, Reason})
            end
    after idle_time(Endpoint) -> unused
    end.

exchange(Socket, Endpoint, ReplyTo, Request, Deadline) ->
    case safely(fun() -> send_and_read(Socket, Endpoint, Request, Deadline) end) of
        {ok, {keep, Response}} ->
            ReplyTo ! {ReplyTo, keep, {ok, Response}},
            idle(Socket, Endpoint);
        {ok, {close, Response}} ->
            ReplyTo ! {ReplyTo, close, {ok, Response}},
            close(Socket);
        {error, Reason} ->
            _ = refuse(ReplyTo, failure(Reason)),
            close(Socket)
    end.

failure(timeout) -> timeout;
failure({unreadable, _, _} = Failure) -> Failure;
failure(Reason) -> {sent, Reason}.

%% While it is active, the socket reports a close and every byte that nobody asked for.
idle(Socket, Endpoint) ->
    case setopts(Socket, [?NORMAL_END, {packet, raw}, {active, once}]) of
        ok -> wait(Socket, Endpoint);
        {error, _} -> close(Socket)
    end.

wait(Socket, Endpoint) ->
    receive
        {request, ReplyTo, Request, Deadline} ->
            case is_quiet(Socket) of
                true ->
                    exchange(Socket, Endpoint, ReplyTo, Request, Deadline);
                false ->
                    _ = refuse(ReplyTo, gone),
                    close(Socket)
            end;
        _ ->
            close(Socket)
    after idle_time(Endpoint) -> close(Socket)
    end.

%% `ssl` hands over what it holds before it answers `setopts`, so its messages are enough. A plain
%% socket is also read once.
is_quiet({Kind, Raw} = Socket) ->
    setopts(Socket, [?END_AT_ONCE, {active, false}]) =:= ok andalso
        receive
            {Tag, _} when Tag =:= tcp_closed; Tag =:= ssl_closed -> false;
            {Tag, _, _} when Tag =:= tcp; Tag =:= ssl; Tag =:= tcp_error; Tag =:= ssl_error -> false
        after 0 -> Kind =:= ssl orelse gen_tcp:recv(Raw, 0, 0) =:= {error, timeout}
        end.

refuse(ReplyTo, Failure) ->
    ReplyTo ! {ReplyTo, close, {error, Failure}},
    unused.

%% A normal end would wait until the server has read the rest of the request.
close({Kind, Raw} = Socket) ->
    _ = has_unsent(Socket) orelse setopts(Socket, [?NORMAL_END]),
    _ = Kind:close(Raw),
    unused.

idle_time(Endpoint) ->
    maps:get(idle, Endpoint, ?IDLE).

%% What it caught could show the request, so neither the reason nor the stack is bound.
safely(Fun) ->
    try
        {ok, Fun()}
    catch
        throw:{stop, Reason} -> {error, Reason};
        _:_ -> {error, failed}
    end.

-spec stop(atom() | {unreadable, atom(), 100..999 | none}) -> no_return().
stop(Reason) ->
    throw({stop, Reason}).

%% The status is added where it is known.
-spec unreadable(atom()) -> no_return().
unreadable(Why) ->
    stop({unreadable, Why, none}).

%% Connecting

connect(#{proxy := {Host, Port}} = Endpoint, Deadline) ->
    Socket = open(Host, Port, Deadline),
    tunnel({gen_tcp, Socket}, Endpoint, Deadline),
    secure(Socket, Endpoint, Deadline);
connect(#{scheme := http, host := Host, port := Port}, Deadline) ->
    {gen_tcp, open(Host, Port, Deadline)};
connect(#{scheme := https, host := Host, port := Port} = Endpoint, Deadline) ->
    secure(open(Host, Port, Deadline), Endpoint, Deadline).

open(Ip, Port, Deadline) when is_tuple(Ip) ->
    Family =
        case tuple_size(Ip) of
            4 -> inet;
            8 -> inet6
        end,
    case open(Ip, Port, Family, Deadline) of
        {ok, Socket} -> Socket;
        {error, Reason} -> stop(Reason)
    end;
open(Name, Port, Deadline) ->
    case open(Name, Port, inet, Deadline) of
        {ok, Socket} ->
            Socket;
        {error, timeout} ->
            stop(timeout);
        {error, First} ->
            case open(Name, Port, inet6, Deadline) of
                {ok, Socket} -> Socket;
                {error, timeout} -> stop(timeout);
                {error, _} -> stop(First)
            end
    end.

open(Host, Port, Family, Deadline) ->
    Options = [
        Family,
        binary,
        {active, false},
        {packet, raw},
        {nodelay, true},
        {keepalive, true},
        ?END_AT_ONCE
    ],
    gen_tcp:connect(Host, Port, Options, left(Deadline)).

tunnel(Socket, #{host := Host, port := Port}, Deadline) ->
    Address = [Host, $:, integer_to_binary(Port)],
    send(Socket, [~"CONNECT ", Address, ~" HTTP/1.1\r\nHost: ", Address, ~"\r\n\r\n"]),
    try head(Socket, Deadline) of
        {_, Status, _} when Status >= 200, Status < 300 -> ok;
        {_, 407, _} -> stop(proxy_wants_a_login);
        _ -> stop(proxy_refused)
    catch
        throw:{stop, {unreadable, _, _}} -> stop(proxy_refused)
    end,
    _ = setopts(Socket, [{packet, raw}]),
    ok.

%% The reason of a TLS failure can hold certificates, so only its name goes on.
secure(Socket, #{host := Host, tls := Tls}, Deadline) ->
    case ssl:connect(Socket, tls(Host, Tls), left(Deadline)) of
        {ok, Secure} -> {ssl, Secure};
        {error, {tls_alert, {Alert, _}}} when is_atom(Alert) -> stop(Alert);
        {error, Reason} when is_atom(Reason) -> stop(Reason);
        {error, _} -> stop(tls_failed)
    end.

%% For an IP address the name is left out, and `ssl` compares the address of the socket. No value
%% of `server_name_indication` may stand for "none", because that ends the comparison. A name in a
%% certificate has no final dot, so that of a full name such as `pdp.example.com.` is cut.
tls(Host, Tls) ->
    Name = [{server_name_indication, string:trim(Host, trailing, ".")} || is_list(Host)],
    MatchFun = public_key:pkix_verify_hostname_match_fun(https),
    Name ++
        [
            {verify, verify_peer},
            {log_level, none},
            {customize_hostname_check, [{match_fun, MatchFun}]}
            | Tls
        ].

%% Sending

send_and_read(Socket, Endpoint, Request, Deadline) ->
    #{method := Method, target := Target, headers := Headers, body := Body} = Request,
    Credential = (maps:get(token, Request, maps:get(key, Endpoint)))(),
    Head = [
        [Method, $\s, Target, ~" HTTP/1.1\r\n"],
        [~"Authorization: Bearer ", Credential, ~"\r\n"],
        [[Name, ~": ", Value, ~"\r\n"] || {Name, Value} <- Headers],
        ~"\r\n"
    ],
    %% Made here, because the two kinds of socket treat a term that is no text differently.
    send(Socket, iolist_to_binary([Head, Body])),
    read(Socket, Deadline).

%% Reading a reply

read(Socket, Deadline) ->
    case head(Socket, Deadline) of
        {Version, Status, Headers} when Status >= 200, Status < 600 ->
            {Body, IsWhole} = body(Socket, Deadline, Status, Headers),
            %% A server can answer early. The rest of the request would then hold up the next one.
            Keeps =
                Version =:= {1, 1} andalso IsWhole andalso
                    not lists:any(fun closes/1, Headers) andalso not has_unsent(Socket),
            Next =
                case Keeps of
                    true -> keep;
                    false -> close
                end,
            {Next, #{status => Status, headers => maps:from_list(Headers), body => Body}};
        {_, Status, _} ->
            stop({unreadable, bad_status, Status})
    end.

%% Informational replies come before the real one. After 101 the connection speaks another protocol.
head(Socket, Deadline) ->
    _ = setopts(Socket, [{packet, http_bin}, {packet_size, ?MAX_HEAD}]),
    case recv(Socket, 0, Deadline) of
        {http_response, Version, Status, _} when Status >= 100, Status < 1000 ->
            Headers = with_status(Status, fun() -> headers(Socket, Deadline, ?MAX_HEAD, []) end),
            case Status < 200 andalso Status =/= 101 of
                true -> head(Socket, Deadline);
                false -> {Version, Status, Headers}
            end;
        {http_response, _, _, _} ->
            unreadable(bad_status);
        _ ->
            unreadable(not_http)
    end.

headers(_, _, Room, _) when Room < 0 ->
    unreadable(headers_too_long);
headers(Socket, Deadline, Room, Read) ->
    case recv(Socket, 0, Deadline) of
        {http_header, _, _, Name, Value} ->
            Size = byte_size(Name) + byte_size(Value) + 4,
            headers(Socket, Deadline, Room - Size, [{lower(Name), trim(Value)} | Read]);
        http_eoh ->
            Read;
        _ ->
            unreadable(not_http)
    end.

with_status(Status, Read) ->
    try
        Read()
    catch
        throw:{stop, {unreadable, Why, none}} -> stop({unreadable, Why, Status})
    end.

%% The body, and whether that is all of it. An error status says what happened, and its text is
%% only for the message. So a long one is cut, and one that cannot be read is empty.
body(Socket, Deadline, Status, Headers) when Status < 300 ->
    with_status(Status, fun() ->
        framed(Socket, Deadline, framing(Status, Headers), {?MAX_BODY, refuse})
    end);
body(Socket, Deadline, Status, Headers) ->
    try
        framed(Socket, Deadline, framing(Status, Headers), {?MAX_ERROR_BODY, cut})
    catch
        throw:{stop, Reason} when Reason =/= timeout -> {<<>>, false}
    end.

framing(Status, _) when Status =:= 204; Status =:= 304 ->
    nothing;
framing(_, Headers) ->
    Codings = [lower(Value) || {~"transfer-encoding", Value} <- Headers],
    Lengths = lists:usort([Value || {~"content-length", Value} <- Headers]),
    case {Codings, Lengths} of
        {[~"chunked"], []} -> chunked;
        {[], [Length]} -> length_of(Length);
        _ -> unclear
    end.

length_of(Text) ->
    case re:run(Text, ~"^[0-9]{1,15}$", [{capture, none}, dollar_endonly]) of
        match -> binary_to_integer(Text);
        nomatch -> unclear
    end.

framed(_, _, nothing, _) ->
    {<<>>, true};
framed(_, _, unclear, _) ->
    unreadable(no_clear_length);
framed(Socket, Deadline, chunked, Limit) ->
    chunks(Socket, Deadline, Limit, <<>>);
framed(Socket, Deadline, Length, {Room, _} = Limit) ->
    IsWhole = fits(Length, Limit),
    _ = setopts(Socket, [{packet, raw}]),
    {bytes(Socket, Deadline, min(Room, Length), <<>>), IsWhole}.

%% Asked before the bytes are read.
fits(Size, {Room, _}) when Size =< Room -> true;
fits(_, {_, cut}) -> false;
fits(_, {_, refuse}) -> unreadable(too_long).

bytes(_, _, 0, Read) ->
    Read;
bytes(Socket, Deadline, Left, Read) ->
    Piece = recv(Socket, min(Left, ?PIECE), Deadline),
    bytes(Socket, Deadline, Left - byte_size(Piece), <<Read/binary, Piece/binary>>).

chunks(Socket, Deadline, {Room, OnMore} = Limit, Read) ->
    _ = setopts(Socket, [{packet, line}, {packet_size, ?MAX_SIZE_LINE}]),
    case chunk_size(line(Socket, Deadline)) of
        0 ->
            trailers(Socket, Deadline, ?MAX_TRAILERS),
            {Read, true};
        Size ->
            IsWhole = fits(Size, Limit),
            _ = setopts(Socket, [{packet, raw}]),
            More = bytes(Socket, Deadline, min(Room, Size), Read),
            case IsWhole of
                true ->
                    recv(Socket, 2, Deadline) =:= ~"\r\n" orelse unreadable(bad_chunk),
                    chunks(Socket, Deadline, {Room - Size, OnMore}, More);
                false ->
                    {More, false}
            end
    end.

chunk_size(Line) ->
    Pattern = ~"^([0-9a-fA-F]{1,8})[ \t]*(?:;.*)?\r\n$",
    case re:run(Line, Pattern, [{capture, [1], binary}, dollar_endonly]) of
        {match, [Digits]} -> binary_to_integer(Digits, 16);
        nomatch -> unreadable(bad_chunk)
    end.

trailers(Socket, Deadline, Left) ->
    case line(Socket, Deadline) of
        ~"\r\n" -> ok;
        _ when Left > 0 -> trailers(Socket, Deadline, Left - 1);
        _ -> unreadable(headers_too_long)
    end.

%% A plain socket can cut a line that is longer than its buffer. Its rest is then the next line.
line(Socket, Deadline) ->
    Line = recv(Socket, 0, Deadline),
    case binary:last(Line) of
        $\n -> Line;
        _ -> unreadable(headers_too_long)
    end.

closes({~"connection", Value}) ->
    Options = binary:split(lower(Value), ~",", [global]),
    lists:member(~"close", [trim(Option) || Option <- Options]);
closes(_) ->
    false.

%% ASCII only: these bytes come from the network and can be anything.
lower(Text) ->
    <<<<(lower_byte(Byte))>> || <<Byte>> <= Text>>.

lower_byte(Byte) when Byte >= $A, Byte =< $Z -> Byte + 32;
lower_byte(Byte) -> Byte.

%% Not a regular expression, whose time grows with the square of the number of spaces.
trim(<<Byte, Text/binary>>) when Byte =:= $\s; Byte =:= $\t -> trim(Text);
trim(Text) -> trim_end(Text, byte_size(Text)).

trim_end(_, 0) ->
    ~"";
trim_end(Text, Size) ->
    case binary:at(Text, Size - 1) of
        Byte when Byte =:= $\s; Byte =:= $\t -> trim_end(Text, Size - 1);
        _ -> binary:part(Text, 0, Size)
    end.

%% Both kinds of socket

-spec send(socket(), iodata()) -> ok.
send({Kind, Socket}, Data) ->
    case Kind:send(Socket, Data) of
        ok -> ok;
        {error, _} -> stop(closed)
    end.

recv({Kind, Socket}, Size, Deadline) ->
    case Kind:recv(Socket, Size, left(Deadline)) of
        {ok, Data} -> Data;
        {error, timeout} -> stop(timeout);
        %% A line that is too long, over TCP and over TLS.
        {error, emsgsize} -> unreadable(headers_too_long);
        {error, {invalid_packet, _}} -> unreadable(headers_too_long);
        {error, _} -> stop(closed)
    end.

%% A closed socket gives an error. With `{inet_backend, socket}` there is no such number, and `send`
%% waits instead.
has_unsent({Kind, Socket}) ->
    Counters =
        case Kind of
            gen_tcp -> inet:getstat(Socket, [send_pend]);
            ssl -> ssl:getstat(Socket, [send_pend])
        end,
    case Counters of
        {ok, [{send_pend, Size}]} -> Size > 0;
        _ -> false
    end.

%% While a reply is read, a socket that has just closed says so at the next read.
-spec setopts(socket(), [gen_tcp:option() | ssl:socket_option()]) -> ok | {error, term()}.
setopts({gen_tcp, Socket}, Options) -> inet:setopts(Socket, Options);
setopts({ssl, Socket}, Options) -> ssl:setopts(Socket, Options).

left(Deadline) ->
    max(0, Deadline - erlang:monotonic_time(millisecond)).
