-module(permitio_relationship_tuples).
-moduledoc """
The relationship tuples of an environment. A tuple connects two resource instances with a relation:
the subject `folder:f1` is the `parent` of the object `document:doc-1`.

```erlang
{ok, _} = permitio_relationship_tuples:create(my_permit, #{
    subject => ~"folder:f1", relation => ~"parent", object_key => ~"document:doc-1"
}),
InFolder = permitio_relationship_tuples:all(my_permit, #{subject => ~"folder:f1"}),
{ok, Tuples} = permitio_pages:to_list(InFolder).
```

The object of a tuple is the field `object_key`. The option that selects tuples by it is `object`.
For the relations themselves, use `m:permitio_resource_relations`.

No print or log shows the attributes in a reply of `list_detailed/2` and `all_detailed/2`. Call such
a value to read it, for example `Attributes()`, or open all of them with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2]).
-export([list_detailed/1, list_detailed/2, all_detailed/1, all_detailed/2]).
-export([create/2, delete/2, bulk_create/2, bulk_delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2`, `all/2`, `list_detailed/2` and `all_detailed/2`. All can be left out. A
tuple has to match every filter.

- `subject`: only the tuples with this subject, such as `~"folder:f1"`, or its ID.
- `subject_type`: only the tuples whose subject is an instance of this resource, such as
  `~"folder"`, or its ID.
- `relation`: only the tuples with this relation, such as `~"parent"`, or its ID.
- `object`: only the tuples with this object, such as `~"document:doc-1"`, or its ID.
- `object_type`: only the tuples whose object is an instance of this resource, such as
  `~"document"`, or its ID.
- `tenant`: only the tuples in this tenant, as its key or ID.
- `page`: the number of the page, from 1. `all/2` and `all_detailed/2` start there. Default: 1.
- `per_page`: how many tuples a page has, at most 100. Default: 30, and 100 for `all/2` and
  `all_detailed/2`.
""".
-type list_options() :: #{
    subject => binary(),
    subject_type => binary(),
    relation => binary(),
    object => binary(),
    object_type => binary(),
    tenant => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {subject, text},
    {subject_type, text},
    {relation, text},
    {object, text},
    {object_type, text},
    {tenant, text}
]).

-doc "Returns the first page of the relationship tuples, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:relationship_tuple_read())}
    | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the relationship tuples that the options select.

The `total_count` of the page is `null`. To count the tuples, use `list_detailed/2` with one tuple
on the page.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:relationship_tuple_read())}
    | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all relationship tuples. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) ->
    permitio_pages:iterator(permitio_models:relationship_tuple_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all relationship tuples that the options select. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:relationship_tuple_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_relationship_tuples",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/relationship_tuples",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, relationship_tuple_read}
    }.

-doc """
Returns the first page of the relationship tuples with their details, as `list_detailed/2` does.
""".
-spec list_detailed(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:relationship_tuple_detailed_read())}
    | {error, permitio:error()}.
list_detailed(Client) ->
    list_detailed(Client, #{}).

-doc """
Returns one page of the relationship tuples that the options select, with the details of the
subject, the relation, the object and the tenant of each.
""".
-spec list_detailed(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:relationship_tuple_detailed_read())}
    | {error, permitio:error()}.
list_detailed(Client, Options) ->
    permitio_call:page(Client, list_detailed_request(Options)).

-doc """
Returns an iterator over all relationship tuples with their details, as `all_detailed/2` does.
""".
-spec all_detailed(permitio:client()) ->
    permitio_pages:iterator(permitio_models:relationship_tuple_detailed_read()).
all_detailed(Client) ->
    all_detailed(Client, #{}).

-doc """
Returns an iterator over all relationship tuples that the options select, with the details of the
subject, the relation, the object and the tenant of each. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all_detailed(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:relationship_tuple_detailed_read()).
all_detailed(Client, Options) ->
    permitio_call:all(Client, list_detailed_request(Options)).

list_detailed_request(Options) ->
    #{
        operation => ~"list_relationship_tuples_detailed",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/relationship_tuples/detailed",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, relationship_tuple_detailed_read}
    }.

-doc """
Creates a relationship tuple. Returns the tuple, also if it exists already.

A resource instance that does not exist is created too, unless it is given by its ID. If neither
exists, the tuple needs a tenant. If one of the two exists, the other is created in the tenant of
that one, so give that tenant or none. If both exist in different tenants, the call fails. The
returned tuple names the tenant.

The kind of the error is `not_found` if the two resources do not have such a relation.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec create(permitio:client(), permitio_models:relationship_tuple_create()) ->
    {ok, permitio_models:relationship_tuple_read()} | {error, permitio:error()}.
create(Client, Tuple) ->
    permitio_call:run(Client, #{
        operation => ~"create_relationship_tuple",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/relationship_tuples",
        server => facts,
        waits => true,
        resend => if_failed,
        body => {{model, relationship_tuple_create}, ~"tuple", Tuple},
        reply => {model, relationship_tuple_read}
    }).

-doc """
Deletes a relationship tuple. If both instances exist but the tuple does not, this does nothing.

The kind of the error is `not_found` if there is no such subject, relation or object.
""".
-spec delete(permitio:client(), permitio_models:relationship_tuple_delete()) ->
    ok | {error, permitio:error()}.
delete(Client, Tuple) ->
    permitio_call:run(Client, #{
        operation => ~"delete_relationship_tuple",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/relationship_tuples",
        server => facts,
        body => {{model, relationship_tuple_delete}, ~"tuple", Tuple}
    }).

-doc """
Creates relationship tuples, at least one and at most 1000, as `create/2` does. Those that exist
already stay as they are. If the API answers with an error, it created none of them.

If neither instance of a tuple exists, the tuple needs the key of a tenant, because the API does not
take an ID here. The kind of the error is `not_found` if a tuple names a relation that does not
exist.
""".
-spec bulk_create(permitio:client(), [permitio_models:relationship_tuple_create()]) ->
    ok | {error, permitio:error()}.
bulk_create(Client, Tuples) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_create_relationship_tuples",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/relationship_tuples/bulk",
        server => facts,
        resend => if_failed,
        field => ~"operations",
        body => {{list, {model, relationship_tuple_create}}, ~"tuples", Tuples}
    }).

-doc """
Deletes relationship tuples, at least one and at most 1000. A tuple that does not exist is skipped
if both of its instances exist.

The kind of the error is `not_found` if a tuple names a subject, a relation or an object that does
not exist. The call then deletes nothing.
""".
-spec bulk_delete(permitio:client(), [permitio_models:relationship_tuple_delete()]) ->
    ok | {error, permitio:error()}.
bulk_delete(Client, Tuples) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_delete_relationship_tuples",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/relationship_tuples/bulk",
        server => facts,
        field => ~"idents",
        body => {{list, {model, relationship_tuple_delete}}, ~"tuples", Tuples}
    }).
