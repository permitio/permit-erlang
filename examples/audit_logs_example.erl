-module(audit_logs_example).
-moduledoc "Shows what a user was denied lately, and reads the decision log of the newest check.".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    %% One page is enough here. permitio_audit_logs:all/2 reads the older ones too.
    {ok, #{items := Denied}} = permitio_audit_logs:list(Permit, #{
        users => [~"bob"], decision => false
    }),
    [
        io:format("~ts may not ~ts a ~ts~n", [User, Action, Type])
     || #{user_key := User, action := Action, resource_type := Type} <- Denied
    ],

    Yesterday = erlang:system_time(second) - 24 * 60 * 60,
    LastDay = permitio_audit_logs:all(Permit, #{timestamp_from => Yesterday}),
    case permitio_pages:next(LastDay) of
        {ok, [#{id := Newest} | _], _Older} -> show(Permit, Newest);
        done -> io:format("there were no checks~n")
    end.

show(Permit, Id) ->
    case permitio_audit_logs:get(Permit, Id) of
        {ok, #{raw_data := RawData}} ->
            %% A function, because it has what the application sent to the PDP.
            io:format("the decision log has ~p~n", [maps:keys(RawData())]);
        {error, #{kind := not_found}} ->
            io:format("the decision log is not there yet~n")
    end.
