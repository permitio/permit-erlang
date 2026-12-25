-module(resource_attributes_example).
-moduledoc """
Adds an attribute to a resource, lists the attributes with their types, and changes and deletes one.

It creates the resource `ticket` for this, and deletes it at the end.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_resources:create(Permit, #{
        key => ~"ticket", name => ~"Ticket", actions => #{read => #{}}
    }),
    {ok, _} = permitio_resource_attributes:create(Permit, ~"ticket", #{
        key => ~"priority", type => ~"number", description => ~"From 1 to 5"
    }),

    %% `null` clears the description, and the type stays as it is.
    {ok, _} = permitio_resource_attributes:update(Permit, ~"ticket", ~"priority", #{
        description => null
    }),
    {ok, #{type := Type}} = permitio_resource_attributes:get(Permit, ~"ticket", ~"priority"),
    io:format("the priority is a ~ts~n", [Type]),

    {ok, Attributes} = permitio_pages:to_list(permitio_resource_attributes:all(Permit, ~"ticket")),
    [io:format("~ts: ~ts~n", [Key, Kind]) || #{key := Key, type := Kind} <- Attributes],

    ok = permitio_resource_attributes:delete(Permit, ~"ticket", ~"priority"),
    {ok, #{items := Left}} = permitio_resource_attributes:list(Permit, ~"ticket"),
    io:format("attributes that are left: ~p~n", [length(Left)]),
    permitio_resources:delete(Permit, ~"ticket").
