-module(resource_instances_example).
-moduledoc """
Saves a document of a tenant with an attribute, changes it, and changes several documents at once.

The environment needs the tenant `engineering` and the resource `document`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    ok = one_instance(Permit),
    several_instances(Permit).

one_instance(Permit) ->
    {ok, _} = permitio_resource_instances:create(Permit, document(~"report-8")),
    %% New attributes replace all old ones.
    {ok, _} = permitio_resource_instances:update(Permit, ~"document:report-8", #{
        attributes => #{confidential => true, pages => 12}
    }),
    {ok, #{attributes := Attributes}} =
        permitio_resource_instances:get(Permit, ~"document:report-8"),
    %% The attributes in a reply are a function, so that no print shows them by accident.
    io:format("report-8 has ~p~n", [Attributes()]),
    permitio_resource_instances:delete(Permit, ~"document:report-8").

several_instances(Permit) ->
    %% Creates the instances, or replaces the attributes of those that exist.
    ok = permitio_resource_instances:bulk_replace(Permit, [
        document(~"plan-1"), document(~"plan-2")
    ]),
    Options = #{resource => ~"document", tenant => ~"engineering"},
    {ok, #{items := Items}} = permitio_resource_instances:list(Permit, Options#{per_page => 10}),
    io:format("the first page has ~p documents~n", [length(Items)]),
    {ok, #{total_count := Total}} =
        permitio_resource_instances:list_detailed(Permit, Options#{per_page => 1}),
    io:format("the tenant has ~p documents~n", [Total]),
    {ok, Found} = permitio_pages:fold(
        fun(#{key := Key}, Keys) -> [Key | Keys] end,
        [],
        permitio_resource_instances:all(Permit, Options#{search => ~"plan"})
    ),
    io:format("found ~p~n", [Found]),
    {ok, Plans} = permitio_pages:to_list(
        permitio_resource_instances:all_detailed(Permit, #{search => [~"plan-1", ~"plan-2"]})
    ),
    [
        io:format("~ts has ~p relationships~n", [Key, length(Relationships)])
     || #{key := Key, relationships := Relationships} <- Plans
    ],
    permitio_resource_instances:bulk_delete(Permit, [~"document:plan-1", ~"document:plan-2"]).

document(Key) ->
    #{
        key => Key,
        resource => ~"document",
        tenant => ~"engineering",
        attributes => #{confidential => false}
    }.
