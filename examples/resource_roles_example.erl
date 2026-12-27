-module(resource_roles_example).
-moduledoc """
Creates a role on single documents, and gives it to the owner of the folder too.

The environment needs the resources `document` and `folder`, and the actions `read` and `write` of
the document.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    ok = roles(Permit),
    ok = derivation(Permit),
    ok = permitio_resource_roles:delete(Permit, ~"document", ~"editor"),
    permitio_resource_roles:delete(Permit, ~"document", ~"viewer").

roles(Permit) ->
    {ok, _} = permitio_resource_roles:create(Permit, ~"document", #{
        key => ~"viewer", name => ~"Viewer", permissions => [~"read"]
    }),
    {ok, _} = permitio_resource_roles:create(Permit, ~"document", #{
        key => ~"editor", name => ~"Editor"
    }),
    %% The permissions of a resource role are actions of its resource, without the resource.
    Permissions = [~"read", ~"write"],
    {ok, _} = permitio_resource_roles:assign_permissions(
        Permit, ~"document", ~"editor", Permissions
    ),
    %% The editor gets `read` from the viewer, so it no longer needs its own.
    {ok, _} = permitio_resource_roles:update(Permit, ~"document", ~"editor", #{
        extended_roles => [~"viewer"]
    }),
    {ok, _} = permitio_resource_roles:remove_permissions(
        Permit, ~"document", ~"editor", [~"read"]
    ),
    {ok, #{permissions := Own}} = permitio_resource_roles:get(Permit, ~"document", ~"editor"),
    io:format("the editor has ~p of its own~n", [Own]),
    {ok, Extended} = permitio_resource_roles:ancestors(Permit, ~"document", ~"editor"),
    io:format("the editor extends ~p~n", [keys(Extended)]),
    {ok, Extending} = permitio_resource_roles:descendants(Permit, ~"document", ~"viewer"),
    io:format("the viewer is extended by ~p~n", [keys(Extending)]),
    {ok, #{items := First}} = permitio_resource_roles:list(Permit, ~"document", #{per_page => 5}),
    io:format("the first page has ~p~n", [keys(First)]),
    {ok, All} = permitio_pages:to_list(permitio_resource_roles:all(Permit, ~"document")),
    io:format("a document has the roles ~p~n", [keys(All)]).

derivation(Permit) ->
    {ok, _} = permitio_resource_relations:create(Permit, ~"document", #{
        key => ~"parent", name => ~"Parent", subject_resource => ~"folder"
    }),
    {ok, _} = permitio_resource_roles:create(Permit, ~"folder", #{
        key => ~"owner", name => ~"Owner"
    }),
    Rule = #{role => ~"owner", on_resource => ~"folder", linked_by_relation => ~"parent"},
    {ok, #{role := Role, on_resource := Resource}} =
        permitio_resource_roles:create_role_derivation(Permit, ~"document", ~"editor", Rule),
    io:format("the ~ts of a ~ts can edit the documents in it~n", [Role, Resource]),
    %% From now on, a user who has any direct role on a document does not get the derived role
    %% there.
    {ok, _} = permitio_resource_roles:update_role_derivation_conditions(
        Permit, ~"document", ~"editor", #{no_direct_roles_on_object => true}
    ),
    ok = permitio_resource_roles:delete_role_derivation(Permit, ~"document", ~"editor", Rule),
    ok = permitio_resource_roles:delete(Permit, ~"folder", ~"owner"),
    permitio_resource_relations:delete(Permit, ~"document", ~"parent").

keys(Roles) ->
    [Key || #{key := Key} <- Roles].
