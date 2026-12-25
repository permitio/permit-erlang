-module(condition_set_rules_example).
-moduledoc """
Lets the users of one set read the documents of another, and takes the permission away again if it
is new.

The environment needs the user set `employees`, and the resource set `public_documents` for the
resource `document`, which has the action `read`. The `condition_sets_example` shows how to create
such sets.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    Rule = #{
        user_set => ~"employees",
        permission => ~"document:read",
        resource_set => ~"public_documents"
    },
    case permitio_condition_set_rules:create(Permit, Rule) of
        {ok, _} ->
            ok = print_rules(Permit),
            permitio_condition_set_rules:delete(Permit, Rule);
        {error, #{kind := conflict}} ->
            io:format("there is already such a rule~n"),
            print_rules(Permit)
    end.

print_rules(Permit) ->
    %% The filter takes the key of the action alone, and not document:read.
    Filters = #{user_set => ~"employees", permission => ~"read"},
    {ok, Rules} = permitio_pages:to_list(permitio_condition_set_rules:all(Permit, Filters)),
    [
        io:format("~ts can ~ts in ~ts~n", [Users, Permission, Documents])
     || #{user_set := Users, permission := Permission, resource_set := Documents} <- Rules
    ],
    ok.
