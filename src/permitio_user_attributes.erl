-module(permitio_user_attributes).
-moduledoc """
The attributes that users can have, with the type of each one. Conditions of a user set can use
them.

```erlang
{ok, _} = permitio_user_attributes:create(my_permit, #{key => ~"department", type => ~"string"}),
{ok, _} = permitio_users:sync(my_permit, #{
    key => ~"alice", attributes => #{department => ~"finance"}
}).
```

A function for one attribute takes its key or its ID. The value that a user has for an attribute
belongs to the user: see `m:permitio_users`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many attributes a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{page => pos_integer(), per_page => pos_integer()}.

-doc "Returns the first page of the user attributes, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:resource_attribute_read())}
    | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the user attributes.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_attribute_read())}
    | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all user attributes. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) ->
    permitio_pages:iterator(permitio_models:resource_attribute_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all user attributes, from the page that the options name. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_attribute_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_user_attributes",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/users/attributes",
        options => {[], Options},
        reply => {model, resource_attribute_read}
    }.

-doc """
Returns a user attribute. The kind of the error is `not_found` if there is no such attribute.
""".
-spec get(permitio:client(), Attribute :: binary()) ->
    {ok, permitio_models:resource_attribute_read()} | {error, permitio:error()}.
get(Client, Attribute) ->
    permitio_call:run(Client, #{
        operation => ~"get_user_attribute",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/users/attributes/{attribute_id}",
        args => #{attribute_id => Attribute},
        reply => {model, resource_attribute_read}
    }).

-doc """
Creates a user attribute. Returns the attribute as the API stored it.

The kind of the error is `conflict` if users already have an attribute with this key.
""".
-spec create(permitio:client(), permitio_models:resource_attribute_create()) ->
    {ok, permitio_models:resource_attribute_read()} | {error, permitio:error()}.
create(Client, Attribute) ->
    permitio_call:run(Client, #{
        operation => ~"create_user_attribute",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/users/attributes",
        body => {{model, resource_attribute_create}, ~"attribute", Attribute},
        reply => {model, resource_attribute_read}
    }).

-doc """
Changes a user attribute, and returns the attribute after the change.

What the map leaves out stays as it is, and `null` clears the description. The kind of the error is
`not_found` if there is no such attribute.
""".
-spec update(
    permitio:client(), Attribute :: binary(), permitio_models:resource_attribute_update()
) ->
    {ok, permitio_models:resource_attribute_read()} | {error, permitio:error()}.
update(Client, Attribute, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_user_attribute",
        method => patch,
        path => ~"/v2/schema/{proj_id}/{env_id}/users/attributes/{attribute_id}",
        args => #{attribute_id => Attribute},
        body => {{model, resource_attribute_update}, ~"update", Update},
        reply => {model, resource_attribute_read}
    }).

-doc """
Deletes a user attribute.

The API does not delete the user sets whose conditions use it, or their rules. Change those first,
because a policy reads a deleted attribute as undefined.

The kind of the error is `not_found` if there is no such attribute. If the call was sent again after
a failure, an attribute that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Attribute :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Attribute) ->
    permitio_call:run(Client, #{
        operation => ~"delete_user_attribute",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/users/attributes/{attribute_id}",
        args => #{attribute_id => Attribute}
    }).
