-module(permitio_resource_action_groups).
-moduledoc """
The action groups of a resource. A group names several actions of the resource, so that one
permission can stand for all of them.

```erlang
{ok, _} = permitio_resource_action_groups:create(my_permit, ~"document", #{
    key => ~"editing", name => ~"Editing", actions => [~"read", ~"write"]
}).
```

A resource and an action group are given by their key or their ID. The actions themselves are in
`m:permitio_resource_actions`.

No print or log shows the attributes of an action group in a reply. Call the value to read them, for
example `Attributes()`, or use `permitio:reveal/1`.
""".

-export([list/2, list/3, all/2, all/3, get/3, create/3, update/4, delete/3]).
-export_type([list_options/0]).

-doc """
The options of `list/3` and `all/3`. All can be left out.

- `attributes`: only action groups that have all these values, such as `#{risk => ~"high"}`. A value
  is a text, a number or a boolean. The API compares the text of the values, with the same case. So
  `true` also finds the text `~"true"`, and `10` does not find a value that was saved as `10.0`.
- `page`: the number of the page, from 1. `all/3` starts there. Default: 1.
- `per_page`: how many action groups a page has, at most 100. Default: 30, and 100 for `all/3`.
""".
-type list_options() :: #{
    attributes => #{atom() | binary() => binary() | number() | boolean()},
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [{attributes, attributes}]).

-doc "Returns the first page of the action groups of a resource, as `list/3` does.".
-spec list(permitio:client(), Resource :: binary()) ->
    {ok, permitio_pages:page(permitio_models:resource_action_group_read())}
    | {error, permitio:error()}.
list(Client, Resource) ->
    list(Client, Resource, #{}).

-doc """
Returns one page of the action groups of a resource that the options select. The counts of the page
are `null`. The page is empty if there is no such resource.
""".
-spec list(permitio:client(), Resource :: binary(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_action_group_read())}
    | {error, permitio:error()}.
list(Client, Resource, Options) ->
    permitio_call:page(Client, list_request(Resource, Options)).

-doc "Returns an iterator over all action groups of a resource. Read it with `m:permitio_pages`.".
-spec all(permitio:client(), Resource :: binary()) ->
    permitio_pages:iterator(permitio_models:resource_action_group_read()).
all(Client, Resource) ->
    all(Client, Resource, #{}).

-doc """
Returns an iterator over all action groups of a resource that the options select. Read it with
`m:permitio_pages`. There are none if there is no such resource.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), Resource :: binary(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_action_group_read()).
all(Client, Resource, Options) ->
    permitio_call:all(Client, list_request(Resource, Options)).

list_request(Resource, Options) ->
    #{
        operation => ~"list_resource_action_groups",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/action_groups",
        args => #{resource_id => Resource},
        options => {?FILTERS, Options},
        reply => {model, resource_action_group_read}
    }.

-doc """
Returns an action group. The kind of the error is `not_found` if there is no such resource or action
group.
""".
-spec get(permitio:client(), Resource :: binary(), ActionGroup :: binary()) ->
    {ok, permitio_models:resource_action_group_read()} | {error, permitio:error()}.
get(Client, Resource, ActionGroup) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_action_group",
        method => get,
        path =>
            <<"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
                "/action_groups/{action_group_id}">>,
        args => #{resource_id => Resource, action_group_id => ActionGroup},
        reply => {model, resource_action_group_read}
    }).

-doc """
Creates an action group. Returns the action group as the API stored it.

The kind of the error is:

- `conflict` if the resource already has an action group or an action with this key.
- `not_found` if there is no such resource, or if it does not have an action that the group names.
""".
-spec create(
    permitio:client(), Resource :: binary(), permitio_models:resource_action_group_create()
) ->
    {ok, permitio_models:resource_action_group_read()} | {error, permitio:error()}.
create(Client, Resource, ActionGroup) ->
    permitio_call:run(Client, #{
        operation => ~"create_resource_action_group",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/action_groups",
        args => #{resource_id => Resource},
        body => {{model, resource_action_group_create}, ~"action_group", ActionGroup},
        reply => {model, resource_action_group_read}
    }).

-doc """
Changes an action group, and returns the action group after the change.

What the map leaves out stays as it is, and `null` clears a field. New actions or attributes replace
all old ones, and an empty list of actions removes all. The kind of the error is `not_found` if
there is no such resource, action group or action.
""".
-spec update(
    permitio:client(),
    Resource :: binary(),
    ActionGroup :: binary(),
    permitio_models:resource_action_group_update()
) ->
    {ok, permitio_models:resource_action_group_read()} | {error, permitio:error()}.
update(Client, Resource, ActionGroup, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_resource_action_group",
        method => patch,
        path =>
            <<"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
                "/action_groups/{action_group_id}">>,
        args => #{resource_id => Resource, action_group_id => ActionGroup},
        body => {{model, resource_action_group_update}, ~"update", Update},
        reply => {model, resource_action_group_read}
    }).

-doc """
Deletes an action group, with the permissions that name it.

The kind of the error is `not_found` if there is no such resource or action group. If the call was
sent again after a failure, an action group that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Resource :: binary(), ActionGroup :: binary()) ->
    ok | {error, permitio:error()}.
delete(Client, Resource, ActionGroup) ->
    permitio_call:run(Client, #{
        operation => ~"delete_resource_action_group",
        method => delete,
        path =>
            <<"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}",
                "/action_groups/{action_group_id}">>,
        args => #{resource_id => Resource, action_group_id => ActionGroup}
    }).
