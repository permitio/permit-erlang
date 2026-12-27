-module(consumer).
%% Uses the package permitio as an application does that has it from Hex.

-export([main/1]).

%% Makes one call and prints the result. The API key and the URLs come from the environment.
-spec main([check | sync | list]) -> ok.
main([Call]) ->
    {ok, _} = application:ensure_all_started(consumer),
    {ok, Permit} = permitio:start_link(#{scope => #{project => ~"p", environment => ~"e"}}),
    call(Call, Permit),
    permitio:stop(Permit).

call(check, Permit) ->
    {ok, IsAllowed} = permitio:check(Permit, ~"john", ~"read", ~"document:budget"),
    io:format("john may read the budget: ~p~n", [IsAllowed]);
call(sync, Permit) ->
    {ok, #{user := #{email := Email}, created := IsNew}} =
        permitio_users:sync(Permit, #{key => ~"item-1", email => ~"ann@example.com"}),
    %% Personal data in a reply is a function, so that no print shows it by accident.
    io:format("~ts is new: ~p~n", [Email(), IsNew]);
call(list, Permit) ->
    {ok, #{items := Users}} = permitio_users:list(Permit),
    [io:format("the address of ~ts: ~ts~n", [Key, shown(E)]) || #{key := Key, email := E} <- Users].

%% A field without a value is `null`.
shown(null) -> ~"none";
shown(Email) -> Email().
