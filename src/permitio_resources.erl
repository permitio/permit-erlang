-module(permitio_resources).
-moduledoc """
The resources of an environment. A resource is a type of object to protect, such as `document`, with
its actions, attributes, roles and relations.

```erlang
{ok, _} = permitio_resources:create(my_permit, #{
    key => ~"document",
    name => ~"Document",
    actions => #{read => #{}, write => #{name => ~"Write"}},
    attributes => #{private => #{type => ~"bool"}},
    roles => #{editor => #{name => ~"Editor", permissions => [~"read", ~"write"]}}
}).
```

A function for one resource takes the key or the ID of the resource. To change one part of a
resource, use `m:permitio_resource_actions`, `m:permitio_resource_action_groups`,
`m:permitio_resource_attributes`, `m:permitio_resource_roles` or `m:permitio_resource_relations`. A
single object, such as one document, is in `m:permitio_resource_instances`.

No print or log shows the attributes of an action or a role in a reply. Call such a value to read
it, for example `Attributes()`, or open all of them with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, replace/3, delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `search`: only resources whose name or key has this text.
- `attributes`: only resources that have all these values in their `type_attributes`, such as
  `#{owner => ~"billing"}`. A value is a text, a number or a boolean. The API compares the text of
  the values, with the same case. So `true` also finds the text `~"true"`, and `10` does not find a
  value that was saved as `10.0`.
- `include_built_in`: whether the list also has the resources that Permit defines itself. Default:
  `false`.
- `include_total_count`: whether the page has a `total_count`, which is `null` without this. The API
  marks this parameter as deprecated. Only for `list/2`: `all/2` refuses it. Default: `false`.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many resources a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    search => binary(),
    attributes => #{atom() | binary() => binary() | number() | boolean()},
    include_built_in => boolean(),
    include_total_count => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {search, any_text},
    {attributes, attributes},
    {include_built_in, flag},
    {include_total_count, flag}
]).

-doc """
Returns the first page of the resources, without those that Permit defines itself, as `list/2` does.
""".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:resource_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the resources that the options select.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over all resources, without those that Permit defines itself. Read it with
`m:permitio_pages`.
""".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:resource_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all resources that the options select. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_resources",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources",
        options => {?FILTERS, Options},
        reply => {model, resource_read}
    }.

-doc "Returns a resource. The kind of the error is `not_found` if there is no such resource.".
-spec get(permitio:client(), Resource :: binary()) ->
    {ok, permitio_models:resource_read()} | {error, permitio:error()}.
get(Client, Resource) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
        args => #{resource_id => Resource},
        reply => {model, resource_read}
    }).

-doc """
Creates a resource, with the actions, attributes, roles and relations that it names. Returns the
resource as the API stored it.

The kind of the error is:

- `conflict` if there is already a resource or a tenant role with this key.
- `not_found` if the resource names another resource, a role or a permission that does not exist.
""".
-spec create(permitio:client(), permitio_models:resource_create()) ->
    {ok, permitio_models:resource_read()} | {error, permitio:error()}.
create(Client, Resource) ->
    permitio_call:run(Client, #{
        operation => ~"create_resource",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources",
        body => {{model, resource_create}, ~"resource", Resource},
        reply => {model, resource_read}
    }).

-doc """
Changes a resource, and returns the resource after the change.

What the map leaves out stays as it is, and `null` clears a field. Each field that the map has
replaces the whole old value. So new actions, attributes, roles or relations must name all that the
resource is to keep. The API deletes the others, with all that `permitio_resource_actions:delete/3`,
`permitio_resource_attributes:delete/3`, `permitio_resource_roles:delete/3` and
`permitio_resource_relations:delete/3` delete, and users can lose access.

One that stays keeps the fields that its new definition leaves out. For the `granted_to` of a role,
see `t:permitio_models:derived_role_block_edit/0`. A relation that stays gets a new description from
the API, which replaces your own.

The kind of the error is `not_found` if there is no such resource, or if the map names another
resource, a role or a permission that does not exist.
""".
-spec update(permitio:client(), Resource :: binary(), permitio_models:resource_update()) ->
    {ok, permitio_models:resource_read()} | {error, permitio:error()}.
update(Client, Resource, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_resource",
        method => patch,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
        args => #{resource_id => Resource},
        body => {{model, resource_update}, ~"update", Update},
        reply => {model, resource_read}
    }).

-doc """
Replaces the definition of a resource, or creates the resource if there is none. Returns the
resource after the change.

This removes the actions that the new definition does not have, and the permissions to perform them.
Without a `urn`, the API resets it. The description, type attributes, attributes, roles and
relations stay as they are if the new definition leaves them out. If it has attributes, roles or
relations, they replace all old ones, as in `update/3`.

The kind of the error is `not_found` if the definition names another resource, a role or a
permission that does not exist.
""".
-spec replace(permitio:client(), Resource :: binary(), permitio_models:resource_replace()) ->
    {ok, permitio_models:resource_read()} | {error, permitio:error()}.
replace(Client, Resource, Replacement) ->
    permitio_call:run(Client, #{
        operation => ~"replace_resource",
        method => put,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
        args => #{resource_id => Resource},
        body => {{model, resource_replace}, ~"replacement", Replacement},
        reply => {model, resource_read}
    }).

-doc """
Deletes a resource with everything that belongs to it: its actions, action groups, attributes,
relations, roles with their assignments, resource sets with their rules, and instances with their
relationship tuples. The API also deletes the relations of other resources to it, and the role
derivations that use them.

The kind of the error is `not_found` if there is no such resource. If the call was sent again after
a failure, a resource that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Resource :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Resource) ->
    permitio_call:run(Client, #{
        operation => ~"delete_resource",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
        args => #{resource_id => Resource}
    }).
