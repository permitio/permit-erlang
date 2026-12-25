-module(permitio_resource_attributes).
-moduledoc """
The attributes of a resource. An attribute has a key and a type, and each instance of the resource
can have a value for it, which the conditions of a resource set can use.

```erlang
{ok, _} = permitio_resource_attributes:create(my_permit, ~"document", #{
    key => ~"private", type => ~"bool", description => ~"Whether only the owner can read it"
}).
```

A resource and an attribute are given by their key or their ID. The attributes of users are in
`m:permitio_user_attributes`.
""".

-export([list/2, list/3, all/2, all/3, get/3, create/3, update/4, delete/3]).
-export_type([list_options/0]).

-doc """
The options of `list/3` and `all/3`. All can be left out.

- `page`: the number of the page, from 1. `all/3` starts there. Default: 1.
- `per_page`: how many attributes a page has, at most 100. Default: 30, and 100 for `all/3`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc "Returns the first page of the attributes of a resource, as `list/3` does.".
-spec list(permitio:client(), Resource :: binary()) ->
    {ok, permitio_pages:page(permitio_models:resource_attribute_read())}
    | {error, permitio:error()}.
list(Client, Resource) ->
    list(Client, Resource, #{}).

-doc """
Returns one page of the attributes of a resource. The counts of the page are `null`. The page is
empty if there is no such resource.
""".
-spec list(permitio:client(), Resource :: binary(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_attribute_read())}
    | {error, permitio:error()}.
list(Client, Resource, Options) ->
    permitio_call:page(Client, list_request(Resource, Options)).

-doc "Returns an iterator over all attributes of a resource. Read it with `m:permitio_pages`.".
-spec all(permitio:client(), Resource :: binary()) ->
    permitio_pages:iterator(permitio_models:resource_attribute_read()).
all(Client, Resource) ->
    all(Client, Resource, #{}).

-doc """
Returns an iterator over all attributes of a resource. Read it with `m:permitio_pages`. There are
none if there is no such resource.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), Resource :: binary(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_attribute_read()).
all(Client, Resource, Options) ->
    permitio_call:all(Client, list_request(Resource, Options)).

list_request(Resource, Options) ->
    #{
        operation => ~"list_resource_attributes",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/attributes",
        args => #{resource_id => Resource},
        options => {[], Options},
        reply => {model, resource_attribute_read}
    }.

-doc """
Returns an attribute. The kind of the error is `not_found` if there is no such resource or
attribute.
""".
-spec get(permitio:client(), Resource :: binary(), Attribute :: binary()) ->
    {ok, permitio_models:resource_attribute_read()} | {error, permitio:error()}.
get(Client, Resource, Attribute) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_attribute",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/attributes/{attribute_id}",
        args => #{resource_id => Resource, attribute_id => Attribute},
        reply => {model, resource_attribute_read}
    }).

-doc """
Creates an attribute. Returns the attribute as the API stored it.

The kind of the error is:

- `conflict` if the resource already has an attribute with this key.
- `not_found` if there is no such resource.
""".
-spec create(
    permitio:client(), Resource :: binary(), permitio_models:resource_attribute_create()
) ->
    {ok, permitio_models:resource_attribute_read()} | {error, permitio:error()}.
create(Client, Resource, Attribute) ->
    permitio_call:run(Client, #{
        operation => ~"create_resource_attribute",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/attributes",
        args => #{resource_id => Resource},
        body => {{model, resource_attribute_create}, ~"attribute", Attribute},
        reply => {model, resource_attribute_read}
    }).

-doc """
Changes an attribute, and returns the attribute after the change.

What the map leaves out stays as it is, and `null` clears a field. The kind of the error is
`not_found` if there is no such resource or attribute.
""".
-spec update(
    permitio:client(),
    Resource :: binary(),
    Attribute :: binary(),
    permitio_models:resource_attribute_update()
) ->
    {ok, permitio_models:resource_attribute_read()} | {error, permitio:error()}.
update(Client, Resource, Attribute, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_resource_attribute",
        method => patch,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/attributes/{attribute_id}",
        args => #{resource_id => Resource, attribute_id => Attribute},
        body => {{model, resource_attribute_update}, ~"update", Update},
        reply => {model, resource_attribute_read}
    }).

-doc """
Deletes an attribute. The API also deletes the resource sets of this resource whose conditions use
it, with the sets below them and the rules of all these sets, so users can lose access. It keeps a
set that uses the attribute only inside a `not`, and the sets of other resources.

The kind of the error is `not_found` if there is no such resource or attribute. If the call was sent
again after a failure, an attribute that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Resource :: binary(), Attribute :: binary()) ->
    ok | {error, permitio:error()}.
delete(Client, Resource, Attribute) ->
    permitio_call:run(Client, #{
        operation => ~"delete_resource_attribute",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/attributes/{attribute_id}",
        args => #{resource_id => Resource, attribute_id => Attribute}
    }).
