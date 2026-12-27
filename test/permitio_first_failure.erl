-module(permitio_first_failure).
-moduledoc false.
%% Reports the first test that fails, is skipped or is cancelled, and ends the run there. EUnit and
%% rebar3 have no option for it. The profile `ci` of rebar.config adds this listener.
-behaviour(eunit_listener).
-export([start/1]).
-export([init/1, handle_begin/3, handle_end/3, handle_cancel/3, terminate/2]).

start(Options) -> eunit_listener:start(?MODULE, Options).

init(Options) -> proplists:get_value(stop, Options, fun stop/1).

handle_begin(_, _, Stop) -> Stop.

handle_end(group, _, Stop) ->
    Stop;
handle_end(test, Data, Stop) ->
    case proplists:get_value(status, Data) of
        ok -> Stop;
        {error, Exception} -> report(Data, eunit_lib:format_exception(Exception), Stop);
        Status -> report(Data, io_lib:format("~tp", [Status]), Stop)
    end.

handle_cancel(_, Data, Stop) ->
    case proplists:get_value(reason, Data) of
        {abort, Reason} -> report(Data, eunit_lib:format_error(Reason), Stop);
        Reason -> report(Data, io_lib:format("cancelled: ~tp", [Reason]), Stop)
    end.

terminate(_, _) -> ok.

report(Data, Reason, Stop) ->
    Test = maps:with([desc, source, line, output], proplists:to_map(Data)),
    _ = Stop(io_lib:format("~nThe tests stop at the first failure: ~tp~n~ts~n", [Test, Reason])),
    Stop.

stop(Text) ->
    io:put_chars(Text),
    halt(1).
