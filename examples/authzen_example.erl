-module(authzen_example).
-moduledoc "Asks the PDP in the terms of AuthZEN.".

-export([run/1]).

-doc """
Asks with one request whether a user may read and write a document.

Always name the tenant: these questions do not use the default tenant of the client.
""".
-spec run(permitio:client()) -> ok.
run(Client) ->
    Alice = #{type => ~"user", id => ~"alice"},
    Report = #{type => ~"document", id => ~"report-7", tenant => ~"acme"},
    Actions = [~"read", ~"write"],
    Evaluations = [
        #{subject => Alice, action => Action, resource => Report}
     || Action <- Actions
    ],
    case permitio_authzen:evaluations(Client, Evaluations) of
        {ok, Decisions} ->
            lists:foreach(fun print/1, lists:zip(Actions, Decisions));
        {error, #{message := Message}} ->
            io:format("no access, because there is no decision: ~ts~n", [Message])
    end.

print({Action, #{decision := true}}) -> io:format("alice may ~ts the report~n", [Action]);
print({Action, #{decision := false}}) -> io:format("alice may not ~ts the report~n", [Action]).
