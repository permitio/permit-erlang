-module(permitio_fixture).
-moduledoc false.
%% Runs a test with a client of a stub, which is the API and the PDP.

-export([run/2, run/3, sent/1, header/2]).
%% The callback of a handler of `logger`.
-export([log/2]).

%% As run/3, with the options of the fixture alone.
-spec run(permitio_stub:plan(), fun((permitio:client(), permitio_stub:stub()) -> term())) -> ok.
run(Plan, Fun) ->
    run(#{}, Plan, Fun).

%% The client has a made-up key, the scope `p` and `e`, and sends nothing again. The options change
%% that. The value `unset` takes an option away.
%%
%% Fails too if a planned reply was not used, if a message stays in the mailbox of the test, or if
%% the logger of the VM got an event.
-spec run(map(), permitio_stub:plan(), Test) -> ok when
    Test :: fun((permitio:client(), permitio_stub:stub()) -> term()).
run(Options, Plan, Fun) ->
    {Stub, Url} = permitio_stub:start(),
    ok = permitio_stub:plan(Stub, Plan),
    Events = ets:new(events, [public, bag]),
    ok = logger:add_handler(?MODULE, ?MODULE, #{config => Events}),
    try
        All = maps:merge(
            #{
                api_key => ~"permit_key_FAKEFAKEFAKE",
                api_url => Url,
                pdp_url => Url,
                scope => #{project => ~"p", environment => ~"e"},
                max_retries => 0
            },
            Options
        ),
        {ok, Client} = permitio:start_link(maps:filter(fun(_, Value) -> Value =/= unset end, All)),
        try
            _ = Fun(Client, Stub),
            check(Stub, Events)
        after
            ok = permitio:stop(Client)
        end
    after
        ok = logger:remove_handler(?MODULE),
        ok = permitio_stub:stop(Stub)
    end.

check(Stub, Events) ->
    case permitio_stub:planned(Stub) of
        Function when is_function(Function) -> ok;
        [] -> ok;
        Unused -> error({replies_that_no_request_took, Unused})
    end,
    case ets:tab2list(Events) of
        [] -> ok;
        Logged -> error({events_of_the_logger, Logged})
    end,
    case process_info(self(), messages) of
        {messages, []} -> ok;
        {messages, Messages} -> error({messages_in_the_mailbox, Messages})
    end.

-spec log(logger:log_event(), logger_handler:config()) -> true.
log(Event, #{config := Events}) ->
    ets:insert(Events, {Event}).

%% Each request as its method, target and JSON body, or `none` if it had no body.
-spec sent(permitio_stub:stub()) -> [{Method :: binary(), Target :: binary(), term()}].
sent(Stub) ->
    [
        {Method, Target, json(Body)}
     || #{method := Method, target := Target, body := Body} <- permitio_stub:requests(Stub)
    ].

json(~"") -> none;
json(Body) -> json:decode(Body).

%% The value of a header in each request, or `none`. The name is in small letters.
-spec header(permitio_stub:stub(), binary()) -> [binary() | none].
header(Stub, Name) ->
    [
        case [Value || {Given, Value} <- Headers, string:lowercase(Given) =:= Name] of
            [] -> none;
            [Value] -> Value
        end
     || #{headers := Headers} <- permitio_stub:requests(Stub)
    ].
