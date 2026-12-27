-module(check_example).
-moduledoc "Asks the PDP what a user may do with a document.".

-export([run/1]).

-doc """
Asks about one document, and then which documents of a list the user may read.

Without an answer of the PDP, nobody gets access.
""".
-spec run(permitio:client()) -> ok.
run(Client) ->
    Report = #{type => ~"document", key => ~"report-7", tenant => ~"acme"},
    case permitio:check(Client, ~"alice", ~"read", Report) of
        {ok, true} ->
            io:format("alice may read the report~n");
        {ok, false} ->
            io:format("alice may not read the report~n");
        {error, #{message := Message}} ->
            io:format("alice may not read the report, because there is no decision: ~ts~n", [
                Message
            ])
    end,
    Documents = [#{id => ~"report-7", title => ~"Report"}, #{id => ~"plan-2", title => ~"Plan"}],
    [io:format("alice sees ~ts~n", [Title]) || #{title := Title} <- readable(Client, Documents)],
    ok.

readable(Client, Documents) ->
    ResourceOf = fun(#{id := Id}) -> #{type => ~"document", key => Id, tenant => ~"acme"} end,
    Options = #{resource => ResourceOf, context => #{ip => ~"203.0.113.7"}},
    case permitio:filter_objects(Client, ~"alice", ~"read", Documents, Options) of
        {ok, Allowed} ->
            Allowed;
        {error, #{message := Message}} ->
            io:format("no document is shown: ~ts~n", [Message]),
            []
    end.
