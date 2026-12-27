-module(permitio_conformance_tests).
-moduledoc false.
%% Plays the wire cases of api-specs/conformance, see the README.md there. The stub server of the
%% kit sends the replies and compares, so this module only makes the calls.
%%
%% CASES=users plays the cases of one service. A method and the ID of a case work too, with a comma
%% between several: CASES=roleAssignments.list,users.get/all

-include_lib("eunit/include/eunit.hrl").

%% The infinite numbers, which Erlang does not have.
-define(SKIPPED, [
    ~"tenants.create/refuses-infinity",
    ~"tenants.create/refuses-minus-infinity",
    ~"tenants.create/refuses-nan",
    ~"tenants.list/refuses-attribute-infinity",
    ~"tenants.list/refuses-attribute-nan"
]).
-define(KEYS, [
    ~"id",
    ~"operation",
    ~"do",
    ~"about",
    ~"client",
    ~"derive",
    ~"repeat",
    ~"take",
    ~"args",
    ~"request",
    ~"reply",
    ~"ok",
    ~"fail",
    ~"hides",
    ~"may_skip"
]).
%% More than a case needs.
-define(TIME, 20000).

-type run() :: #{
    stub := port(),
    api := binary(),
    pdp := binary(),
    control := binary(),
    %% {passed, Operation} for a case with a result, {called, {Module, Function}} and {skipped, Id}.
    done := ets:table(),
    %% What the SDK showed in the case that runs: {event | text, Text}.
    shown := ets:table(),
    log_level := logger:level() | all | none
}.

wire_cases_test_() ->
    Selected = [
        {Case, Secrets}
     || {#{~"id" := Id, ~"do" := Do} = Case, Secrets} <- cases(), is_selected([Id | names(Do)])
    ],
    {setup, fun start/0, fun stop/1, fun(Run) ->
        [
            {"CASES names a case", ?_assertNotEqual([], Selected)},
            [
                {Id, {timeout, 2 * ?TIME div 1000, fun() -> play(Case, Secrets, Run) end}}
             || {#{~"id" := Id} = Case, Secrets} <- Selected
            ],
            {"skips only what Erlang does not have", fun() -> check_skipped(Run) end},
            {"each operation has a case with a result", fun() -> check_operations(Run) end},
            {"each function has a unit test", fun() -> check_unit_tests(Run) end}
        ]
    end}.

%% The stub looks for the texts that a case hides only in what the runner kept.
keeps_the_error_of_a_client_that_does_not_start_test() ->
    Shown = ets:new(shown, [bag]),
    Run = #{api => ~"ftp://a", pdp => ~"http://b", shown => Shown, done => ets:new(done, [])},
    {fail, #{kind := invalid_config, message := Message}} =
        call(#{}, #{~"api_key" => ~"k"}, Run),
    ?assertMatch(
        [_ | _], [
            Text
         || {text, Text} <- ets:tab2list(Shown), binary:match(Text, Message) =/= nomatch
        ]
    ).

%% The files

%% Each case with the secrets of its file.
cases() ->
    lists:append([cases(File) || File <- filelib:wildcard("api-specs/conformance/*.json")]).

cases(File) ->
    #{~"format" := 1, ~"secrets" := Secrets, ~"cases" := Cases} = read(File),
    ?assertEqual([], lists:usort(lists:flatmap(fun maps:keys/1, Cases)) -- ?KEYS),
    [{Case, Secrets} || Case <- Cases].

read(File) ->
    {ok, Text} = file:read_file(File),
    json:decode(Text).

%% The names by which CASES selects a method. A route without a method has none.
names(null) -> [];
names(Do) -> [hd(binary:split(Do, ~".")), Do].

is_selected(Names) ->
    case string:lexemes(os:getenv("CASES", ""), ", ") of
        [] -> true;
        Given -> lists:any(fun(Name) -> lists:member(list_to_binary(Name), Names) end, Given)
    end.

%% The stub server

-spec start() -> run().
start() ->
    {ok, _} = application:ensure_all_started(permitio),
    Stub = open_port({spawn_executable, os:find_executable("python3")}, [
        {args, ["-B", "api-specs/kit.py", "stub", "--until-eof"]}, {line, 1024}, binary, exit_status
    ]),
    #{~"api" := Api, ~"pdp" := Pdp, ~"control" := Control} =
        receive
            {Stub, {data, {eol, Line}}} -> json:decode(Line);
            {Stub, {exit_status, Status}} -> error({the_stub_ended, Status})
        after ?TIME -> error(the_stub_does_not_start)
        end,
    Shown = ets:new(shown, [public, bag]),
    #{level := Level} = logger:get_primary_config(),
    %% Takes every event of the logger, so none of them goes to the terminal.
    ok = logger:add_primary_filter(?MODULE, {fun keep_event/2, Shown}),
    ok = logger:set_primary_config(level, all),
    #{
        stub => Stub,
        api => Api,
        pdp => Pdp,
        control => Control,
        done => ets:new(done, [public]),
        shown => Shown,
        log_level => Level
    }.

%% The stub ends with its standard input.
-spec stop(run()) -> ok.
stop(#{stub := Stub, log_level := Level, done := Done}) ->
    ok = logger:set_primary_config(level, Level),
    ok = logger:remove_primary_filter(?MODULE),
    true = port_close(Stub),
    io:format(user, "~nOperations with a result: ~b of ~b~n", [
        length(done(passed, Done)), length(operations())
    ]).

%% Sends a command to the stub, on a connection of its own.
command(#{control := Control}, Path, Body) ->
    #{host := Host, port := Port} = uri_string:parse(Control),
    {ok, Socket} = gen_tcp:connect(binary_to_list(Host), Port, [binary, {active, false}]),
    Text = json:encode(Body),
    Length = integer_to_binary(iolist_size(Text)),
    ok = gen_tcp:send(Socket, [
        [~"POST ", Path, ~" HTTP/1.1\r\nHost: stub\r\nConnection: close\r\n"],
        [~"Content-Length: ", Length, ~"\r\n\r\n", Text]
    ]),
    case binary:split(until_closed(Socket), ~"\r\n\r\n") of
        [<<"HTTP/1.1 200 ", _/binary>>, Reply] -> json:decode(Reply);
        Refused -> error({the_stub_refused, Path, Refused})
    end.

until_closed(Socket) ->
    case gen_tcp:recv(Socket, 0, ?TIME) of
        {ok, Data} -> <<Data/binary, (until_closed(Socket))/binary>>;
        {error, closed} -> ~""
    end.

%% One case

play(#{~"id" := Id, ~"operation" := Operation} = Case, Secrets, Run) ->
    #{done := Done, shown := Shown} = Run,
    _ = command(Run, ~"/case", #{id => Id}),
    true = ets:delete_all_objects(Shown),
    case in_own_process(fun() -> call(Case, Secrets, Run) end) of
        {ok, Result} ->
            finish(Case, #{ok => Result}, Run),
            ets:insert(Done, {{passed, Operation}});
        {fail, Fail} ->
            finish(Case, #{fail => Fail}, Run);
        {unsupported, Reason} ->
            finish(Case, #{unsupported => Reason}, Run),
            ets:insert(Done, {{skipped, Id}});
        {error, Text} ->
            error({mistake_in_the_case, Text})
    end.

finish(Case, Result, #{shown := Shown} = Run) ->
    Events = [Text || {event, Text} <- ets:tab2list(Shown)],
    case Case of
        #{~"client" := #{~"log" := true}} -> ok;
        %% The SDK logs nothing by itself.
        #{} -> ?assertEqual([], Events)
    end,
    Texts = Events ++ [Text || {text, Text} <- ets:tab2list(Shown)],
    #{~"problems" := Problems} = command(Run, ~"/verdict", Result#{texts => Texts}),
    ?assertEqual([], Problems).

%% A call that dies or hangs fails only its own case.
in_own_process(Fun) ->
    {Pid, Monitor} = spawn_monitor(fun() -> exit({result, Fun()}) end),
    receive
        {'DOWN', Monitor, process, Pid, {result, Result}} -> Result;
        {'DOWN', Monitor, process, Pid, Reason} -> error({the_call_died, Reason})
    after ?TIME ->
        exit(Pid, kill),
        error(the_call_does_not_return)
    end.

call(Case, Secrets, #{api := Api, pdp := Pdp, done := Done, shown := Shown}) ->
    #{~"api_key" := Key} = Secrets,
    Defaults = #{~"api_key" => Key, ~"api_url" => Api, ~"pdp_url" => Pdp},
    Settings = maps:merge(Defaults, filled(maps:get(~"client", Case, #{}), Secrets)),
    %% Makes a call of the SDK, and keeps what it returned.
    Apply = fun(Module, Function, Arguments) ->
        ets:insert(Done, {{called, {Module, Function}}}),
        Result = apply(Module, Function, Arguments),
        keep(Shown, text, [Result]),
        Result
    end,
    try
        maybe
            {ok, Client} ?= permitio_dispatcher:open(Settings, Apply),
            try
                View = derive(maps:to_list(maps:get(~"derive", Case, #{})), Client),
                keep(Shown, text, [Client, View, sys:get_state(Client), sys:get_status(Client)]),
                Args = filled(map_get(~"args", Case), Secrets),
                Times = lists:seq(1, maps:get(~"repeat", Case, 1)),
                lists:last([call_once(Case, View, Args, Apply) || _ <- Times])
            after
                ok = permitio:stop(Client)
            end
        end
    catch
        throw:{unsupported, Reason} -> {unsupported, Reason}
    end.

derive([], Client) ->
    Client;
derive([{~"scope", #{~"project" := Project, ~"environment" := Environment}}], Client) ->
    permitio:with_scope(Client, Project, Environment);
derive([{~"scope", #{~"project" := Project}}], Client) ->
    permitio:with_scope(Client, Project);
derive([{~"timeout_ms", Timeout}], Client) ->
    permitio:with_timeout(Client, Timeout);
derive([{~"wait_for_sync", #{~"ms" := Wait, ~"policy" := ~"ignore"}}], Client) ->
    permitio:wait_for_sync(Client, {Wait, ignore});
derive([{~"wait_for_sync", #{~"ms" := Wait, ~"policy" := ~"fail"}}], Client) ->
    permitio:wait_for_sync(Client, {Wait, fail});
derive([{~"wait_for_sync", #{~"ms" := Wait}}], Client) ->
    permitio:wait_for_sync(Client, Wait).

call_once(#{~"do" := Do} = Case, Client, Args, Apply) ->
    Answer =
        case Case of
            #{~"take" := Take} ->
                maybe
                    {ok, Items, _} ?= permitio_dispatcher:iterate(Client, Do, Args, Take, Apply),
                    {ok, Items}
                end;
            #{} ->
                permitio_dispatcher:dispatch(Client, Do, Args, Apply)
        end,
    ?assertEqual({messages, []}, process_info(self(), messages)),
    Answer.

filled(#{~"$secret" := Name} = Mark, Secrets) when map_size(Mark) =:= 1 ->
    map_get(Name, Secrets);
filled(#{} = Map, Secrets) ->
    #{Name => filled(Value, Secrets) || Name := Value <- Map};
filled(List, Secrets) when is_list(List) ->
    [filled(Value, Secrets) || Value <- List];
filled(Value, _) ->
    Value.

%% On one line, because a line break in the middle of a text would hide it from the stub.
keep(Shown, Kind, Terms) ->
    ets:insert(Shown, [
        {Kind, unicode:characters_to_binary(io_lib:format(Format, [Term]))}
     || Term <- Terms, Format <- ["~0p", "~0tp"]
    ]).

keep_event(Event, Shown) ->
    true = keep(Shown, event, [Event]),
    stop.

%% After all cases

done(What, Done) ->
    lists:sort([Name || {{Kind, Name}} <- ets:tab2list(Done), Kind =:= What]).

check_skipped(#{done := Done}) ->
    Expected = [
        Id
     || Id <- ?SKIPPED, is_selected([Id | names(hd(binary:split(Id, ~"/")))])
    ],
    ?assertEqual(Expected, done(skipped, Done)).

check_operations(#{done := Done}) ->
    ?assertEqual([], operations() -- done(passed, Done)).

%% The operations of the API and the routes of the PDP container that CASES selects.
operations() ->
    #{~"operations" := Operations, ~"container_routes" := Routes} = read("api-specs/ir.json"),
    [
        Id
     || #{~"id" := Id, ~"service" := Service, ~"method" := Method} <- Operations,
        is_selected(names(<<Service/binary, ".", Method/binary>>))
    ] ++
        [Id || #{~"id" := Id, ~"operation" := Do} <- Routes, is_selected(names(Do))].

%% The cases are the same for all SDKs, so what only this one does needs a test of its own.
check_unit_tests(#{done := Done}) ->
    Called = done(called, Done),
    Tested = #{Module => tested(Module) || {Module, _} <- Called},
    ?assertEqual(
        [],
        [
            Call
         || {Module, Function} = Call <- Called, not lists:member(Function, map_get(Module, Tested))
        ]
    ).

%% The names in the tests of a module, without those of functions of other modules.
tested(Module) ->
    lists:usort(
        lists:flatmap(
            fun(Tests) ->
                {ok, Forms} = epp:parse_file("test/" ++ atom_to_list(Tests) ++ ".erl", []),
                names_of(Module, Forms)
            end,
            tests_of(Module)
        )
    ).

tests_of(permitio) -> [permitio_tests, permitio_client_tests];
tests_of(Module) -> [list_to_atom(atom_to_list(Module) ++ "_tests")].

names_of(Module, {remote, _, {atom, _, Other}, {atom, _, _}}) when Other =/= Module -> [];
names_of(_, {atom, _, Name}) -> [Name];
names_of(Module, Parts) when is_tuple(Parts) -> names_of(Module, tuple_to_list(Parts));
names_of(Module, [Part | Rest]) -> names_of(Module, Part) ++ names_of(Module, Rest);
names_of(_, _) -> [].
