-module(permitio_condition_sets).
-moduledoc """
The condition sets of an environment. A user set holds the users, and a resource set the resources,
whose attributes match its conditions.

```erlang
{ok, _} = permitio_condition_sets:create(my_permit, #{
    key => ~"adults",
    name => ~"Adults",
    type => ~"userset",
    conditions => #{allOf => [#{allOf => [#{~"user.age" => #{~"greater-than" => 17}}]}]}
}).
```

A rule gives a user set a permission on a resource set: see `m:permitio_condition_set_rules`.

A set can have a parent of the same type, and for the same resource. It then holds only what matches
its own conditions and those of all sets above it.

A function for one condition set takes the key or the ID of the set.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export([ancestors/2, descendants/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `search`: only condition sets whose name or key has this text.
- `type`: only user sets, `~"userset"`, or only resource sets, `~"resourceset"`.
- `include_total_count`: whether the page has a `total_count`, which is `null` without this. The API
  marks this parameter as deprecated. Only `list/2` takes it. Default: `false`.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many condition sets a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    search => binary(),
    type => permitio_models:condition_set_type(),
    include_total_count => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {search, any_text},
    {type, any_text},
    {include_total_count, flag}
]).

-doc "Returns the first page of the condition sets, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:condition_set_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the condition sets that the options select.

The API leaves out the sets that it makes itself for roles and resources. `get/2` can read them.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:condition_set_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over all condition sets, without those that `list/2` leaves out. Read it with
`m:permitio_pages`.
""".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:condition_set_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all condition sets that the options select, without those that `list/2`
leaves out. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:condition_set_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_condition_sets",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets",
        options => {?FILTERS, Options},
        reply => {model, condition_set_read}
    }.

-doc """
Returns a condition set. The kind of the error is `not_found` if there is no such condition set.
""".
-spec get(permitio:client(), ConditionSet :: binary()) ->
    {ok, permitio_models:condition_set_read()} | {error, permitio:error()}.
get(Client, ConditionSet) ->
    permitio_call:run(Client, #{
        operation => ~"get_condition_set",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets/{condition_set_id}",
        args => #{condition_set_id => ConditionSet},
        reply => {model, condition_set_read}
    }).

-doc """
Creates a condition set. Returns the set as the API stored it.

A resource set needs the `type` `~"resourceset"` and a `resource_id`. A user set has no resource, so
a `resource_id` with the type `~"userset"`, or without a type, is refused.

To put the set under a parent, give the ID of the parent and not its key, which the API answers with
an error.

The API also stores some conditions that it cannot apply, and this call does not report it. A later
`get/2` can name the problem, in `render_issue` of the set.

The kind of the error is:

- `api`, with the status 400, if the set has no conditions.
- `api`, with the status 406, if the parent has another type or resource.
- `conflict` if there is already a condition set or a role with this key.
- `not_found` if there is no such resource or parent.
- `validation` if the API does not accept the conditions. `additional_info` of the error can hold a
  report for each problem.
""".
-spec create(permitio:client(), permitio_models:condition_set_create()) ->
    {ok, permitio_models:condition_set_read()} | {error, permitio:error()}.
create(Client, ConditionSet) ->
    permitio_call:run(Client, #{
        operation => ~"create_condition_set",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets",
        body => {{model, condition_set_create}, ~"condition_set", ConditionSet},
        check => fun fits_the_type/1,
        reply => {model, condition_set_read}
    }).

%% Without a type, the API makes a user set, which has no resource.
fits_the_type(#{~"resource_id" := _} = Json) ->
    maps:get(~"type", Json, ~"userset") =/= ~"userset" orelse
        permitio_codec:refuse(
            ~"condition_set.resource_id",
            <<"is for a resource set, and this is a user set. ",
                "Set the type to resourceset, or leave the resource_id out">>
        );
fits_the_type(_) ->
    true.

-doc """
Changes a condition set, and returns the set after the change.

What the map leaves out stays as it is, and `null` clears a field. Each field that the map has
replaces the whole old value. A parent is given by its ID and not its key.

The API also stores some conditions that it cannot apply, and this call does not report it. Checks
then use the conditions from before this update until you correct them. A later `get/2` can name the
problem, in `render_issue` of the set.

So do not empty the conditions to take access away. The API cannot apply an empty map, nor an empty
group in a user set without a parent, and the users keep their access. A set with a parent and an
empty group matches all that the parent matches. To take access away, delete the rules of the set
with `permitio_condition_set_rules:delete/2`, or delete the set.

The kind of the error is:

- `api`, with the status 406, if the parent has another type or resource, or is the condition set
  itself or a set below it.
- `not_found` if there is no such condition set or parent.
- `validation` if the API does not accept the conditions. `additional_info` of the error can hold a
  report for each problem.
""".
-spec update(
    permitio:client(), ConditionSet :: binary(), permitio_models:condition_set_update()
) -> {ok, permitio_models:condition_set_read()} | {error, permitio:error()}.
update(Client, ConditionSet, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_condition_set",
        method => patch,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets/{condition_set_id}",
        args => #{condition_set_id => ConditionSet},
        body => {{model, condition_set_update}, ~"update", Update},
        reply => {model, condition_set_read}
    }).

-doc """
Deletes a condition set with its rules. The API also deletes all sets below it, which
`descendants/2` returns, with their rules, so users can lose access.

The kind of the error is `not_found` if there is no such condition set. If the call was sent again
after a failure, a condition set that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), ConditionSet :: binary()) -> ok | {error, permitio:error()}.
delete(Client, ConditionSet) ->
    permitio_call:run(Client, #{
        operation => ~"delete_condition_set",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets/{condition_set_id}",
        args => #{condition_set_id => ConditionSet}
    }).

-doc """
Returns the parent of a condition set, the parent of the parent, and so on, from the parent up. The
API gives all of them in one reply.

The kind of the error is `not_found` if there is no such condition set.
""".
-spec ancestors(permitio:client(), ConditionSet :: binary()) ->
    {ok, [permitio_models:condition_set_read()]} | {error, permitio:error()}.
ancestors(Client, ConditionSet) ->
    permitio_call:run(Client, #{
        operation => ~"get_condition_set_ancestors",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets/{condition_set_id}/ancestors",
        args => #{condition_set_id => ConditionSet},
        reply => {list, {model, condition_set_read}}
    }).

-doc """
Returns the condition sets whose parent is a condition set, their own children, and so on, in the
order of the API. The API gives all of them in one reply.

The kind of the error is `not_found` if there is no such condition set.
""".
-spec descendants(permitio:client(), ConditionSet :: binary()) ->
    {ok, [permitio_models:condition_set_read()]} | {error, permitio:error()}.
descendants(Client, ConditionSet) ->
    permitio_call:run(Client, #{
        operation => ~"get_condition_set_descendants",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/condition_sets/{condition_set_id}/descendants",
        args => #{condition_set_id => ConditionSet},
        reply => {list, {model, condition_set_read}}
    }).
