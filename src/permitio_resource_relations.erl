-module(permitio_resource_relations).
-moduledoc """
The relations of a resource to other resources, such as a folder that is the parent of a document. A
relation is defined on its object, which is the document in this example, and names its subject.

```erlang
{ok, _} = permitio_resource_relations:create(my_permit, ~"document", #{
    key => ~"parent", name => ~"Parent", subject_resource => ~"folder"
}).
```

The functions take the key or the ID of the resource and of the relation. To connect two objects by
a relation, use `m:permitio_relationship_tuples`. To give a role to users who have another role on a
related resource, use `permitio_resource_roles:create_role_derivation/4`.
""".

-export([list/2, list/3, all/2, all/3, get/3, create/3, delete/3]).
-export_type([list_options/0]).

-doc """
The options of `list/3` and `all/3`. All can be left out.

- `page`: the number of the page, from 1. `all/3` starts there. Default: 1.
- `per_page`: how many relations a page has, at most 100. Default: 30, and 100 for `all/3`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc "Returns the first page of the relations of a resource, as `list/3` does.".
-spec list(permitio:client(), Resource :: binary()) ->
    {ok, permitio_pages:page(permitio_models:relation_read())} | {error, permitio:error()}.
list(Client, Resource) ->
    list(Client, Resource, #{}).

-doc """
Returns one page of the relations of a resource. It is empty if there is no such resource.
""".
-spec list(permitio:client(), Resource :: binary(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:relation_read())} | {error, permitio:error()}.
list(Client, Resource, Options) ->
    permitio_call:page(Client, list_request(Resource, Options)).

-doc "Returns an iterator over all relations of a resource, as `all/3` does.".
-spec all(permitio:client(), Resource :: binary()) ->
    permitio_pages:iterator(permitio_models:relation_read()).
all(Client, Resource) ->
    all(Client, Resource, #{}).

-doc """
Returns an iterator over all relations of a resource, from the page that the options name. Read it
with `m:permitio_pages`.

There are none if there is no such resource. A wrong option is an error of the first page.
""".
-spec all(permitio:client(), Resource :: binary(), list_options()) ->
    permitio_pages:iterator(permitio_models:relation_read()).
all(Client, Resource, Options) ->
    permitio_call:all(Client, list_request(Resource, Options)).

list_request(Resource, Options) ->
    #{
        operation => ~"list_resource_relations",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/relations",
        args => #{resource_id => Resource},
        options => {[], Options},
        reply => {model, relation_read}
    }.

-doc """
Returns a relation. The kind of the error is `not_found` if there is no such resource or relation.
""".
-spec get(permitio:client(), Resource :: binary(), Relation :: binary()) ->
    {ok, permitio_models:relation_read()} | {error, permitio:error()}.
get(Client, Resource, Relation) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_relation",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/relations/{relation_id}",
        args => #{resource_id => Resource, relation_id => Relation},
        reply => {model, relation_read}
    }).

-doc """
Creates a relation. `Resource` is its object, and the `subject_resource` of the map its subject.
Returns the relation as the API stored it.

The kind of the error is:

- `conflict` if the resource already has a relation with this key.
- `not_found` if there is no such resource or subject resource.
""".
-spec create(permitio:client(), Resource :: binary(), permitio_models:relation_create()) ->
    {ok, permitio_models:relation_read()} | {error, permitio:error()}.
create(Client, Resource, Relation) ->
    permitio_call:run(Client, #{
        operation => ~"create_resource_relation",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/relations",
        args => #{resource_id => Resource},
        body => {{model, relation_create}, ~"relation", Relation},
        reply => {model, relation_read}
    }).

-doc """
Deletes a relation, with the relationship tuples and the role derivations that use it. Users lose
the access that they had through them.

The kind of the error is `not_found` if there is no such resource or relation. If the call was sent
again after a failure, a relation that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Resource :: binary(), Relation :: binary()) ->
    ok | {error, permitio:error()}.
delete(Client, Resource, Relation) ->
    permitio_call:run(Client, #{
        operation => ~"delete_resource_relation",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/relations/{relation_id}",
        args => #{resource_id => Resource, relation_id => Relation}
    }).
