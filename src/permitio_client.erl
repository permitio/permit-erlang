-module(permitio_client).
-moduledoc false.
%% Holds the settings, the connections and the scope of one client. It never waits for the network.
-behaviour(gen_server).

-export([start_link/3, open/1, with/2]).
-export([settings/2, connection/3, give_back/2, scope/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, format_status/1]).
-export([look_up/4]).
-export_type([view/0, overrides/0]).

%% What a view changes. The next call checks it.
-type overrides() :: #{
    timeout => term(),
    scope => term(),
    wait_for_sync => term(),
    %% For several calls that end at one time, with the time limit that it came from.
    deadline => {EndsAt :: integer(), Limit :: pos_integer()}
}.
-type view() :: {permitio_view, gen_server:server_ref(), overrides()}.

-record(state, {
    settings :: permitio_config:settings(),
    endpoints :: permitio_config:endpoints(),
    %% The one that was used last comes first, so that the others can end.
    idle = #{api => [], pdp => []} :: #{api | pdp => [pid()]},
    %% With the monitor of the process that uses it.
    busy = #{} :: #{pid() => {api | pdp, reference()}},
    scope = unknown :: unknown | {known, permitio:scope()},
    %% With the monitor of the caller whose deadline it has.
    lookup = none :: none | {pid(), reference()},
    %% The callers that wait for the scope, by their monitors.
    waiting = #{} :: #{reference() => {gen_server:from(), Deadline :: integer()}}
}).

%% A name, or none. The endpoints stay here, so that a call does not copy the list of the CAs.
-spec start_link(permitio_config:settings(), permitio_config:endpoints(), [Name :: atom()]) ->
    {ok, pid()} | {error, {already_started, pid()}}.
start_link(Settings, Endpoints, []) ->
    gen_server:start_link(?MODULE, {Settings, Endpoints}, []);
start_link(Settings, Endpoints, [Name]) ->
    gen_server:start_link({local, Name}, ?MODULE, {Settings, Endpoints}, []).

%% Only this function and with/2 know the form of a view.
-spec open(term()) -> {ok, gen_server:server_ref(), overrides()} | {error, wrong}.
open({permitio_view, Client, Overrides}) ->
    maybe
        {ok, Client, _} ?= open(Client),
        {ok, Client, Overrides}
    end;
open(Unset) when Unset =:= undefined; Unset =:= null; Unset =:= nil ->
    {error, wrong};
open(Client) when is_pid(Client), node(Client) =:= node(); is_atom(Client) ->
    {ok, Client, #{}};
open(_) ->
    {error, wrong}.

-spec with(gen_server:server_ref() | view(), overrides()) -> view().
with({permitio_view, Client, Overrides}, New) ->
    {permitio_view, Client, maps:merge(Overrides, New)};
with(Client, New) ->
    {permitio_view, Client, New}.

-spec settings(gen_server:server_ref(), Ms :: pos_integer()) ->
    {ok, permitio_config:settings()} | {error, closed | timeout}.
settings(Client, Time) ->
    ask(Client, settings, Time).

%% The process that calls this has the connection until it gives it back or ends.
-spec connection(gen_server:server_ref(), api | pdp, Deadline :: integer()) ->
    {ok, pid()} | {error, closed | timeout}.
connection(Client, Server, Deadline) ->
    ask(Client, {connection, Server, Deadline}, left(Deadline)).

%% The next call of this process finds the connection, because messages between two processes keep
%% their order.
-spec give_back(gen_server:server_ref(), pid()) -> ok.
give_back(Client, Connection) ->
    gen_server:cast(Client, {idle, Connection}).

%% The scope of the API key. `lost`: the lookup ended without a result.
-spec scope(gen_server:server_ref(), Deadline :: integer()) ->
    {ok, permitio:scope()} | {error, closed | timeout | lost | permitio:error()}.
scope(Client, Deadline) ->
    ask(Client, {scope, Deadline}, left(Deadline)).

ask(Client, Question, Time) ->
    try
        gen_server:call(Client, Question, Time)
    catch
        exit:{timeout, _} -> {error, timeout};
        exit:_ -> {error, closed}
    end.

-spec init({permitio_config:settings(), permitio_config:endpoints()}) -> {ok, #state{}}.
init({Settings, Endpoints}) ->
    _ = process_flag(trap_exit, true),
    _ = process_flag(sensitive, true),
    {ok, #state{settings = Settings, endpoints = Endpoints}}.

-spec handle_call(term(), gen_server:from(), #state{}) ->
    {reply, term(), #state{}} | {noreply, #state{}}.
handle_call(settings, _, #state{settings = Settings} = State) ->
    {reply, {ok, Settings}, State};
handle_call({connection, Server, Deadline}, {Caller, _}, State) ->
    %% A caller whose time is over has left, and would keep the connection from the others.
    case left(Deadline) of
        0 -> {reply, {error, timeout}, State};
        _ -> check_out(Server, Caller, State)
    end;
handle_call({scope, _}, _, #state{scope = {known, Scope}} = State) ->
    {reply, {ok, Scope}, State};
handle_call({scope, Deadline}, {Caller, _} = From, #state{waiting = Waiting} = State) ->
    Monitor = monitor(process, Caller),
    {noreply, looking_up(0, State#state{waiting = Waiting#{Monitor => {From, Deadline}}})};
handle_call(_, _, State) ->
    {reply, {error, unknown_request}, State}.

-spec handle_cast(term(), #state{}) -> {noreply, #state{}}.
handle_cast({idle, Connection}, #state{idle = Idle, busy = Busy} = State) ->
    case Busy of
        #{Connection := {Server, _}} ->
            #{Server := Others} = Idle,
            Free = free(Connection, State),
            {noreply, Free#state{idle = Idle#{Server := [Connection | Others]}}};
        #{} ->
            {noreply, State}
    end;
handle_cast(_, State) ->
    {noreply, State}.

-spec handle_info(term(), #state{}) -> {noreply, #state{}}.
handle_info({{caller_of, Connection}, _, process, _, _}, State) ->
    exit(Connection, kill),
    {noreply, State};
handle_info({'DOWN', Monitor, process, _, _}, #state{waiting = Waiting} = State) ->
    {noreply, caller_ended(Monitor, State#state{waiting = maps:remove(Monitor, Waiting)})};
handle_info({'EXIT', Lookup, Reason}, #state{lookup = {Lookup, _}} = State) ->
    Answer =
        case Reason of
            {shutdown, {scope, Found}} -> Found;
            _ -> {error, lost}
        end,
    {noreply, looked_up(Answer, State#state{lookup = none})};
handle_info({'EXIT', Pid, _}, State) ->
    #state{idle = Idle} = Free = free(Pid, State),
    {noreply, Free#state{idle = maps:map(fun(_, Pids) -> lists:delete(Pid, Pids) end, Idle)}};
handle_info(_, State) ->
    {noreply, State}.

-spec terminate(term(), #state{}) -> ok.
terminate(_, #state{idle = Idle, busy = Busy, lookup = Lookup}) ->
    Linked = lists:append([maps:keys(Busy), [Pid || {Pid, _} <- [Lookup]] | maps:values(Idle)]),
    lists:foreach(fun(Pid) -> exit(Pid, {shutdown, stopped}) end, Linked).

-spec format_status(gen_server:format_status()) -> gen_server:format_status().
format_status(Status) ->
    maps:map(
        fun
            (log, _) -> [];
            (Key, _) when Key =:= state; Key =:= message; Key =:= reason -> hidden;
            (_, Value) -> Value
        end,
        Status
    ).

%% Connections

check_out(Server, Caller, #state{idle = Idle, busy = Busy, endpoints = Endpoints} = State) ->
    {Connection, Rest} =
        case Idle of
            #{Server := [First | Others]} -> {First, Others};
            #{} -> {permitio_http:start_link(maps:get(Server, Endpoints)), []}
        end,
    Monitor = monitor(process, Caller, [{tag, {caller_of, Connection}}]),
    {reply, {ok, Connection}, State#state{
        idle = Idle#{Server := Rest}, busy = Busy#{Connection => {Server, Monitor}}
    }}.

free(Connection, #state{busy = Busy} = State) ->
    case maps:take(Connection, Busy) of
        {{_, Monitor}, Others} ->
            true = demonitor(Monitor, [flush]),
            State#state{busy = Others};
        error ->
            State
    end.

%% The scope of the API key

%% One process asks for all callers, until the last deadline of those that wait now. Its answer is
%% the reason of its end, so that there is exactly one.
looking_up(Wait, #state{lookup = none, waiting = Waiting, settings = Settings} = State) ->
    {Deadline, Last} = lists:max([{Ends, Monitor} || Monitor := {_, Ends} <- Waiting]),
    Lookup = proc_lib:spawn_link(?MODULE, look_up, [self(), Settings, Deadline, Wait]),
    State#state{lookup = {Lookup, Last}};
looking_up(_, State) ->
    State.

%% If the server does not answer, a lookup goes on until the deadline of its caller. Without that
%% caller there is no reason to wait so long, so the others get a new lookup.
caller_ended(Monitor, #state{lookup = {Lookup, Monitor}} = State) ->
    exit(Lookup, kill),
    look_up_again(0, {error, timeout}, State#state{lookup = none});
caller_ended(_, State) ->
    State.

-spec look_up(
    Client :: pid(), permitio_config:settings(), Deadline :: integer(), WaitMs :: non_neg_integer()
) -> no_return().
look_up(Client, Settings, Deadline, Wait) ->
    _ = process_flag(sensitive, true),
    ok = proc_lib:set_label(permitio_scope_lookup),
    Answer =
        try
            timer:sleep(Wait),
            permitio_call:look_up_scope(Client, Settings, Deadline)
        catch
            _:_ -> {error, lost}
        end,
    exit({shutdown, {scope, Answer}}).

%% A failure is not kept. Only a lookup without time left starts again, for those that have time.
looked_up({ok, Scope}, State) ->
    answer({ok, Scope}, State#state{scope = {known, Scope}});
looked_up({error, timeout}, State) ->
    look_up_again(0, {error, timeout}, State);
looked_up({late, Wait, Error}, State) ->
    look_up_again(Wait, {error, Error}, State);
looked_up({error, Error}, State) ->
    answer({error, Error}, State).

%% The others get the answer.
look_up_again(Wait, Answer, #state{waiting = Waiting} = State) ->
    Patient = maps:filter(fun(_, {_, Deadline}) -> left(Deadline) > Wait end, Waiting),
    Others = maps:without(maps:keys(Patient), Waiting),
    Answered = answer(Answer, State#state{waiting = Others}),
    case maps:size(Patient) of
        0 -> Answered;
        _ -> looking_up(Wait, Answered#state{waiting = Patient})
    end.

answer(Answer, #state{waiting = Waiting} = State) ->
    Reply = fun(Monitor, {From, _}) ->
        true = demonitor(Monitor, [flush]),
        gen_server:reply(From, Answer)
    end,
    ok = maps:foreach(Reply, Waiting),
    State#state{waiting = #{}}.

left(Deadline) ->
    max(0, Deadline - erlang:monotonic_time(millisecond)).
