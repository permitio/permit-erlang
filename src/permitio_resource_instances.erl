-module(permitio_resource_instances).
-moduledoc """
The resource instances of an environment, which are the objects to protect, such as one document in
a tenant.

```erlang
{ok, _} = permitio_resource_instances:create(my_permit, #{
    key => ~"report-7",
    resource => ~"document",
    tenant => ~"acme",
    attributes => #{confidential => true}
}),
{ok, _} = permitio_resource_instances:get(my_permit, ~"document:report-7").
```

A function for one instance takes it with its resource, such as `~"document:report-7"`, or takes its
ID.

Attributes take numbers from -2^63 to 2^64-1. Send a larger number as text. An integer keeps every
digit, and a decimal number is a float of 64 bits.

No print or log shows the attributes of an instance in a reply. Call the value to read them, for
example `Attributes()`, or open all of them with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2]).
-export([list_detailed/1, list_detailed/2, all_detailed/1, all_detailed/2]).
-export([get/2, create/2, update/3, delete/2, bulk_replace/2, bulk_delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2`, `all/2`, `list_detailed/2` and `all_detailed/2`. All can be left out.

- `resource`: only instances of this resource, as its key or ID, such as `~"document"`.
- `search`: only instances that match this text, or one of a list of texts. Each is an ID, or a key
  without its resource, such as `~"report-7"`. `list/2` and `all/2` find every key that contains a
  text, in upper or lower case, and take at most 25 texts. `list_detailed/2` and `all_detailed/2`
  find only equal keys, and take at most 100.
- `tenant`: only instances in this tenant, as its key or ID.
- `page`: the number of the page, from 1. `all/2` and `all_detailed/2` start there. Default: 1.
- `per_page`: how many instances a page has, at most 100. Default: 30, and 100 for `all/2` and
  `all_detailed/2`.
""".
-type list_options() :: #{
    resource => binary(),
    search => binary() | [binary()],
    tenant => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {resource, text},
    {search, texts},
    {tenant, text}
]).

-doc "Returns the first page of the resource instances, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:resource_instance_read())}
    | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the resource instances that the options select, without their relationships.

The `total_count` of the page is `null`. To count the instances, use `list_detailed/2` with
`per_page => 1`.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_instance_read())}
    | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over all resource instances, without their relationships. Read it with
`m:permitio_pages`.
""".
-spec all(permitio:client()) ->
    permitio_pages:iterator(permitio_models:resource_instance_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all resource instances that the options select, without their
relationships. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_instance_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_resource_instances",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/resource_instances",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, resource_instance_read}
    }.

-doc "Returns the first page of the resource instances, as `list_detailed/2` does.".
-spec list_detailed(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:resource_instance_detailed_read())}
    | {error, permitio:error()}.
list_detailed(Client) ->
    list_detailed(Client, #{}).

-doc """
Returns one page of the resource instances that the options select, with their relationships.
""".
-spec list_detailed(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_instance_detailed_read())}
    | {error, permitio:error()}.
list_detailed(Client, Options) ->
    permitio_call:page(Client, list_detailed_request(Options)).

-doc """
Returns an iterator over all resource instances, with their relationships. Read it with
`m:permitio_pages`.
""".
-spec all_detailed(permitio:client()) ->
    permitio_pages:iterator(permitio_models:resource_instance_detailed_read()).
all_detailed(Client) ->
    all_detailed(Client, #{}).

-doc """
Returns an iterator over all resource instances that the options select, with their relationships.
Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all_detailed(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_instance_detailed_read()).
all_detailed(Client, Options) ->
    permitio_call:all(Client, list_detailed_request(Options)).

list_detailed_request(Options) ->
    #{
        operation => ~"list_resource_instances_detailed",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/resource_instances/detailed",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, resource_instance_detailed_read}
    }.

-doc """
Returns a resource instance. The kind of the error is `not_found` if there is no such instance.
""".
-spec get(permitio:client(), Instance :: binary()) ->
    {ok, permitio_models:resource_instance_read()} | {error, permitio:error()}.
get(Client, Instance) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_instance",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/resource_instances/{instance_id}",
        server => facts,
        args => #{instance_id => Instance},
        %% That path has the list of `list_detailed/2`.
        check => fun(_) ->
            permitio_codec:to_json(string, Instance, ~"instance_id") =/= ~"detailed" orelse
                permitio_codec:refuse(
                    ~"instance_id",
                    <<"is detailed, which is no instance. Name it with its resource, ",
                        "such as document:detailed, or use its ID">>
                )
        end,
        reply => {model, resource_instance_read}
    }).

-doc """
Creates a resource instance. Returns the instance as the API stored it.

The kind of the error is:

- `conflict` if the resource already has an instance with this key.
- `not_found` if there is no such resource or tenant.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec create(permitio:client(), permitio_models:resource_instance_create()) ->
    {ok, permitio_models:resource_instance_read()} | {error, permitio:error()}.
create(Client, Instance) ->
    permitio_call:run(Client, #{
        operation => ~"create_resource_instance",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/resource_instances",
        server => facts,
        waits => true,
        body => {{model, resource_instance_create}, ~"instance", Instance},
        reply => {model, resource_instance_read}
    }).

-doc """
Changes the attributes of a resource instance, and returns the instance after the change.

New attributes replace all old ones, and `null` clears them. If the map leaves them out, they stay
as they are. The kind of the error is `not_found` if there is no such instance.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec update(permitio:client(), Instance :: binary(), permitio_models:resource_instance_update()) ->
    {ok, permitio_models:resource_instance_read()} | {error, permitio:error()}.
update(Client, Instance, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_resource_instance",
        method => patch,
        path => ~"/v2/facts/{proj_id}/{env_id}/resource_instances/{instance_id}",
        server => facts,
        waits => true,
        args => #{instance_id => Instance},
        body => {{model, resource_instance_update}, ~"update", Update},
        reply => {model, resource_instance_read}
    }).

-doc """
Deletes a resource instance, with its relationship tuples and the assignments of roles on it.

The kind of the error is `not_found` if there is no such instance. If the call was sent again after
a failure, an instance that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Instance :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Instance) ->
    permitio_call:run(Client, #{
        operation => ~"delete_resource_instance",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/resource_instances/{instance_id}",
        server => facts,
        args => #{instance_id => Instance}
    }).

-doc """
Creates each resource instance that does not exist, and replaces the attributes of each one that
does. The list has at least one instance, and each instance once. The API limits how many one call
takes, see [bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

Each map has the keys of the resource and the tenant, because the API does not take IDs here. An
instance that exists loses its attributes if the map leaves them out, and stays in its tenant even
if the map names another. If the API answers with an error, it changed nothing.

The kind of the error is `not_found` if an instance names a resource or a tenant that does not
exist.
""".
-spec bulk_replace(permitio:client(), [permitio_models:resource_instance_create()]) ->
    ok | {error, permitio:error()}.
bulk_replace(Client, Instances) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_replace_resource_instances",
        method => put,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/resource_instances",
        server => facts,
        field => ~"operations",
        body => {{list, {model, resource_instance_create}}, ~"instances", Instances}
    }).

-doc """
Deletes resource instances, at least one, as `delete/2` does. The list has each instance with its
resource, such as `~"document:report-7"`, because the API does not take IDs here. The API limits how
many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

Instances that do not exist are skipped. The kind of the error is `not_found` if an instance names a
resource that does not exist. The call then deletes nothing.
""".
-spec bulk_delete(permitio:client(), Instances :: [binary()]) -> ok | {error, permitio:error()}.
bulk_delete(Client, Instances) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_delete_resource_instances",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/resource_instances",
        server => facts,
        field => ~"idents",
        body => {{list, string}, ~"instances", Instances}
    }).
