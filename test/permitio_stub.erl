-module(permitio_stub).
-moduledoc false.
%% A local HTTP server for tests. It records each request and plays the planned replies.
-behaviour(gen_server).

-export([start/0, start/1, stop/1, plan/2, planned/1]).
-export([requests/1, connections/1, open_connections/1, tunneled/1, ca/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2]).
-export([accept/2]).
-export_type([stub/0, kind/0, plan/0, step/0, action/0, request/0]).

-type stub() :: pid().
%% `tls` has a certificate for localhost, 127.0.0.1 and ::1.
-type kind() :: tcp | inet6 | tls | {tls, Names :: [string() | inet:ip_address()]}.
%% Each request takes the next step, whatever the request is. A function answers every request.
-type plan() :: [step()] | fun((request()) -> step()).
%% The actions of a list are played one after the other for one request.
-type step() :: action() | [action()].
-type action() ::
    %% With the right `Content-Length`. The first form writes the value as JSON.
    {reply, Status :: 200..999, Json :: term()}
    | {reply, Status :: 200..999, Headers :: [{binary(), binary()}], Body :: iodata()}
    %% These bytes as they are.
    | {raw, iodata()}
    %% Sends nothing for this time.
    | {stall, Ms :: non_neg_integer()}
    %% Closes the connection.
    | drop
    %% Closes the connection in the middle of a body.
    | cut
    %% Answers `CONNECT localhost:PORT` and passes all bytes on, as a proxy does.
    | tunnel.
-type request() :: #{
    method := binary(),
    target := binary(),
    headers := [{binary(), binary()}],
    body := binary(),
    %% The bytes of the first line and the headers, as they arrived.
    head := binary(),
    %% The name that a TLS client asked for.
    server_name := string() | none
}.

-record(state, {
    listener :: listener(),
    ca = none :: none | public_key:der_encoded(),
    plan = [] :: plan(),
    %% The last one first.
    requests = [] :: [request()],
    tunneled = [] :: iodata(),
    connections = 0 :: non_neg_integer(),
    accepting :: undefined | pid(),
    open = [] :: [pid()]
}).
-type listener() :: {gen_tcp, gen_tcp:socket()} | {ssl, ssl:listen_socket()}.

-define(TLS_KEY, {key, {namedCurve, secp256r1}}).
-define(DIGEST, {digest, sha256}).

-spec start() -> {stub(), Url :: binary()}.
start() ->
    start(tcp).

%% The stub ends with the process that starts it.
-spec start(kind()) -> {stub(), Url :: binary()}.
start(Kind) ->
    {ok, Stub} = gen_server:start_link(?MODULE, Kind, []),
    {Stub, gen_server:call(Stub, url)}.

-spec stop(stub()) -> ok.
stop(Stub) ->
    true = unlink(Stub),
    gen_server:stop(Stub).

-spec plan(stub(), plan()) -> ok.
plan(Stub, Plan) ->
    gen_server:call(Stub, {plan, Plan}).

%% What no request has taken yet.
-spec planned(stub()) -> plan().
planned(Stub) ->
    gen_server:call(Stub, planned).

%% The first one first.
-spec requests(stub()) -> [request()].
requests(Stub) ->
    gen_server:call(Stub, requests).

%% How many connections were opened, also those without a TLS handshake.
-spec connections(stub()) -> non_neg_integer().
connections(Stub) ->
    gen_server:call(Stub, connections).

-spec open_connections(stub()) -> non_neg_integer().
open_connections(Stub) ->
    gen_server:call(Stub, open_connections).

%% The bytes that clients sent through a tunnel.
-spec tunneled(stub()) -> binary().
tunneled(Stub) ->
    gen_server:call(Stub, tunneled).

%% The certificate of the authority that signed the one of a TLS stub.
-spec ca(stub()) -> public_key:der_encoded().
ca(Stub) ->
    gen_server:call(Stub, ca).

init(Kind) ->
    _ = process_flag(trap_exit, true),
    {Listener, Ca} = listen(Kind),
    {ok, accept_next(#state{listener = Listener, ca = Ca})}.

handle_call({request, Request}, _, #state{requests = Requests} = State) ->
    {Step, Plan} = next(State#state.plan),
    {reply, Step, State#state{plan = Plan, requests = [Request | Requests]}};
handle_call(accepted, {Pid, _}, #state{connections = Count, open = Open} = State) ->
    {reply, ok, accept_next(State#state{connections = Count + 1, open = [Pid | Open]})};
handle_call({tunneled, Data}, _, #state{tunneled = Before} = State) ->
    {reply, ok, State#state{tunneled = [Before, Data]}};
handle_call({plan, Plan}, _, State) ->
    {reply, ok, State#state{plan = Plan}};
handle_call(planned, _, State) ->
    {reply, State#state.plan, State};
handle_call(requests, _, State) ->
    {reply, lists:reverse(State#state.requests), State};
handle_call(connections, _, State) ->
    {reply, State#state.connections, State};
handle_call(open_connections, _, State) ->
    {reply, length(State#state.open), State};
handle_call(tunneled, _, State) ->
    {reply, iolist_to_binary(State#state.tunneled), State};
handle_call(ca, _, State) ->
    {reply, State#state.ca, State};
handle_call(url, _, State) ->
    {reply, url(State#state.listener), State}.

handle_cast(_, State) ->
    {noreply, State}.

handle_info({'EXIT', Pid, _}, #state{open = Open} = State) ->
    {noreply, State#state{open = lists:delete(Pid, Open)}}.

terminate(_, #state{accepting = Accepting, open = Open}) ->
    lists:foreach(fun(Pid) -> exit(Pid, kill) end, [Accepting | Open]).

next([Step | Rest]) -> {Step, Rest};
next([]) -> {{reply, 500, [], ~"no reply was planned"}, []};
next(Answer) -> {{answer, Answer}, Answer}.

accept_next(#state{listener = Listener} = State) ->
    State#state{accepting = spawn_link(?MODULE, accept, [self(), Listener])}.

%% Listening

listen(tcp) ->
    {listen_tcp({127, 0, 0, 1}, []), none};
listen(inet6) ->
    {listen_tcp({0, 0, 0, 0, 0, 0, 0, 1}, [inet6]), none};
listen(tls) ->
    listen({tls, ["localhost", {127, 0, 0, 1}, {0, 0, 0, 0, 0, 0, 0, 1}]});
listen({tls, Names}) ->
    {ok, _} = application:ensure_all_started(ssl),
    {Ca, Config} = certificate(Names),
    Options = [{log_level, none} | options({127, 0, 0, 1})] ++ Config,
    {ok, Listener} = ssl:listen(0, Options),
    {{ssl, Listener}, Ca}.

listen_tcp(Ip, Family) ->
    {ok, Listener} = gen_tcp:listen(0, Family ++ options(Ip)),
    {gen_tcp, Listener}.

options(Ip) ->
    [binary, {active, false}, {ip, Ip}, {backlog, 1024}, {reuseaddr, true}, {nodelay, true}].

url({gen_tcp, Listener}) ->
    {ok, {Ip, Port}} = inet:sockname(Listener),
    Host =
        case tuple_size(Ip) of
            4 -> inet:ntoa(Ip);
            8 -> [$[, inet:ntoa(Ip), $]]
        end,
    url(~"http://", Host, Port);
url({ssl, Listener}) ->
    {ok, {_, Port}} = ssl:sockname(Listener),
    url(~"https://", ~"localhost", Port).

url(Scheme, Host, Port) ->
    iolist_to_binary([Scheme, Host, $:, integer_to_binary(Port)]).

%% Made in memory, so that no key is in a file.
certificate(Names) ->
    #{cert := Ca} = Root = public_key:pkix_test_root_cert("Test authority", [?DIGEST, ?TLS_KEY]),
    Extension = {'Extension', {2, 5, 29, 17}, false, [alternative_name(Name) || Name <- Names]},
    Chain = #{root => Root, intermediates => [], peer => [?DIGEST, ?TLS_KEY]},
    #{server_config := Config} = public_key:pkix_test_data(#{
        server_chain => Chain#{peer := [?DIGEST, ?TLS_KEY, {extensions, [Extension]}]},
        client_chain => Chain
    }),
    {Ca, Config}.

alternative_name(Ip) when tuple_size(Ip) =:= 4 -> {iPAddress, list_to_binary(tuple_to_list(Ip))};
alternative_name(Ip) when tuple_size(Ip) =:= 8 ->
    {iPAddress, <<<<Part:16>> || Part <- tuple_to_list(Ip)>>};
alternative_name(Name) ->
    {dNSName, Name}.

%% One process for each connection. It accepts, and then the stub starts the next one.

-spec accept(stub(), listener()) -> ok.
accept(Stub, {gen_tcp, Listener}) ->
    Socket = accepted(fun() -> gen_tcp:accept(Listener) end),
    ok = gen_server:call(Stub, accepted),
    serve(Stub, {gen_tcp, Socket}, ~"");
accept(Stub, {ssl, Listener}) ->
    Accepted = accepted(fun() -> ssl:transport_accept(Listener) end),
    ok = gen_server:call(Stub, accepted),
    case ssl:handshake(Accepted, 5000) of
        {ok, Socket} -> serve(Stub, {ssl, Socket}, ~"");
        {error, _} -> ok
    end.

%% macOS gives an error for a connection that the client reset before it was accepted.
accepted(Accept) ->
    case Accept() of
        {ok, Socket} -> Socket;
        {error, Reason} when Reason =:= einval; Reason =:= econnaborted -> accepted(Accept)
    end.

serve(Stub, Socket, Received) ->
    maybe
        {ok, Request, Rest} ?= read(Socket, Received),
        {open, Next} ?= play(actions(Stub, Request), {Stub, Socket, Request}, Rest),
        serve(Stub, Socket, Next)
    else
        closed -> close(Socket)
    end.

actions(Stub, Request) ->
    Step =
        case gen_server:call(Stub, {request, Request}) of
            {answer, Answer} -> Answer(Request);
            Planned -> Planned
        end,
    case is_list(Step) of
        true -> Step;
        false -> [Step]
    end.

read(Socket, Received) ->
    case binary:split(Received, ~"\r\n\r\n") of
        [Head, Rest] ->
            [FirstLine | Lines] = binary:split(Head, ~"\r\n", [global]),
            [Method, Target, _] = binary:split(FirstLine, ~" ", [global]),
            Headers = [list_to_tuple(binary:split(Line, ~": ")) || Line <- Lines],
            Length = content_length(Headers),
            case Rest of
                <<Body:Length/binary, Next/binary>> ->
                    Request = #{
                        method => Method,
                        target => Target,
                        headers => Headers,
                        body => Body,
                        head => Head,
                        server_name => server_name(Socket)
                    },
                    {ok, Request, Next};
                _ ->
                    read_more(Socket, Received)
            end;
        [_] ->
            read_more(Socket, Received)
    end.

read_more({Kind, Socket} = Connection, Received) ->
    case Kind:recv(Socket, 0) of
        {ok, Data} -> read(Connection, <<Received/binary, Data/binary>>);
        {error, _} -> closed
    end.

content_length(Headers) ->
    lists:sum([
        binary_to_integer(Value)
     || {Name, Value} <- Headers, string:equal(Name, ~"content-length", true)
    ]).

server_name({gen_tcp, _}) ->
    none;
server_name({ssl, Socket}) ->
    case ssl:connection_information(Socket, [sni_hostname]) of
        {ok, [{sni_hostname, Name}]} -> Name;
        {ok, []} -> none
    end.

%% Playing a step

play([], _, Received) ->
    {open, Received};
play([Action | Rest], Connection, Received) ->
    case act(Action, Connection, Received) of
        {open, Next} -> play(Rest, Connection, Next);
        closed -> closed
    end.

act({reply, Status, Json}, Connection, Received) ->
    Headers = [{~"Content-Type", ~"application/json"}],
    act({reply, Status, Headers, json:encode(Json)}, Connection, Received);
act({reply, Status, Headers, Body}, Connection, Received) ->
    Length = [{~"Content-Length", integer_to_binary(iolist_size(Body))} || Status =/= 204],
    Head = [
        [~"HTTP/1.1 ", integer_to_binary(Status), ~" Planned\r\n"],
        [[Name, ~": ", Value, ~"\r\n"] || {Name, Value} <- Length ++ Headers]
    ],
    act({raw, [Head, ~"\r\n", Body]}, Connection, Received);
act({raw, Data}, {_, {Kind, Socket}, _}, Received) ->
    case Kind:send(Socket, Data) of
        ok -> {open, Received};
        {error, _} -> closed
    end;
act({stall, Ms}, {_, Socket, _}, Received) ->
    stall(Socket, now_ms() + Ms, Received);
act(drop, _, _) ->
    closed;
act(cut, Connection, Received) ->
    Start = ~"HTTP/1.1 200 Planned\r\nContent-Length: 1000\r\n\r\n{\"allow\":true}",
    _ = act({raw, Start}, Connection, Received),
    closed;
act(tunnel, {Stub, {gen_tcp, Client}, #{method := ~"CONNECT", target := Target}}, ~"") ->
    [<<"localhost", _/binary>>, Port] = binary:split(Target, ~":"),
    {ok, Server} = gen_tcp:connect({127, 0, 0, 1}, binary_to_integer(Port), [
        binary, {active, true}, {nodelay, true}
    ]),
    ok = gen_tcp:send(Client, ~"HTTP/1.1 200 Connection established\r\n\r\n"),
    ok = inet:setopts(Client, [{active, true}]),
    pass_on(Stub, Client, Server).

%% Reads, so that it sees when the client closes the connection.
stall({Kind, Socket} = Connection, End, Received) ->
    case Kind:recv(Socket, 0, max(0, End - now_ms())) of
        {ok, Data} -> stall(Connection, End, <<Received/binary, Data/binary>>);
        {error, timeout} -> {open, Received};
        {error, _} -> closed
    end.

pass_on(Stub, Client, Server) ->
    receive
        {tcp, Client, Data} ->
            ok = gen_server:call(Stub, {tunneled, Data}),
            _ = gen_tcp:send(Server, Data),
            pass_on(Stub, Client, Server);
        {tcp, Server, Data} ->
            _ = gen_tcp:send(Client, Data),
            pass_on(Stub, Client, Server);
        {tcp_closed, _} ->
            _ = gen_tcp:close(Server),
            closed;
        {tcp_error, _, _} ->
            pass_on(Stub, Client, Server)
    end.

close({Kind, Socket}) ->
    _ = Kind:close(Socket),
    ok.

now_ms() ->
    erlang:monotonic_time(millisecond).
