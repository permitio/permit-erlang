-module(permitio_elements).
-moduledoc """
Logs users in to Permit Elements, and does what they can do there: access requests and operation
approvals.

Early access, all but `login_as/3`: the API can change, and these functions with it, also in a
minor release.

```erlang
{ok, #{error := null, elements_token := Token}} =
    permitio_elements:login_as(my_permit, ~"alice", ~"acme"),
{ok, #{items := Requests}} =
    permitio_elements:list_access_requests(my_permit, ~"document-access", Token, #{
        tenant => ~"acme"
    }).
```

`login_as/3` uses the API key of the client. The other functions act as the user who is logged in:
they take the `elements_token` of the login, and send it in place of the API key. The client does
not keep it. The kind of the error is `unauthorized` if the token is not valid, or no longer valid.
Then log the user in again.

`Config` is the key or the ID of an Elements configuration, see `m:permitio_elements_configs`. An
access request or an operation approval is named by its ID.

To do the same for a user who is not logged in, use `m:permitio_access_requests`.

No print or log shows the URL and the tokens of a login, and the email and the names of users in a
list. Call such a value to read it, or open all of them with `permitio:reveal/1`.
""".

-export([login_as/3]).
-export([list_access_requests/3, list_access_requests/4]).
-export([all_access_requests/3, all_access_requests/4]).
-export([get_access_request/4, create_access_request/4, update_access_request_reviewer/5]).
-export([approve_access_request/5, deny_access_request/5, cancel_access_request/4]).
-export([list_operation_approvals/3, list_operation_approvals/4]).
-export([get_operation_approval/4, create_operation_approval/4]).
-export([update_operation_approval_reviewer/5]).
-export([approve_operation_approval/5, deny_operation_approval/5, cancel_operation_approval/4]).
-export_type([elements_token/0]).
-export_type([list_access_requests_options/0, list_operation_approvals_options/0]).

-doc "The `elements_token` that `login_as/3` returned, as the hidden value that it is or opened.".
-type elements_token() :: binary() | permitio:hidden(binary()).

-doc """
The options of `list_access_requests/4` and `all_access_requests/4`. All can be left out.

- `resource`: only the requests for this resource, as its key or ID.
- `resource_instance_id`: only the requests for this resource instance, as its key without the
  resource, such as `~"doc-1"`, or its ID. A configuration for the instances of a resource needs it:
  without it, the API answers with the status 400. For a configuration for tenants, the API ignores
  it.
- `role`: only the requests for this role, as its key or ID.
- `status`: only the requests with this status, such as `~"pending"`.
- `tenant`: only the requests in this tenant, as its key or ID. The client does not keep the
  tenant that the user logged in to, so give it in each call.
- `page`: the number of the page, from 1. `all_access_requests/4` starts there. Default: 1.
- `per_page`: how many requests a page has, at most 100. Default: 30, and 100 for
  `all_access_requests/4`.
""".
-type list_access_requests_options() :: #{
    resource => binary(),
    resource_instance_id => binary(),
    role => binary(),
    status => permitio_models:request_status(),
    tenant => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc """
The options of `list_operation_approvals/4`. All can be left out.

- `resource`: only the approvals for this resource, as its key or ID.
- `resource_instance`: only the approvals for this resource instance, as its key or ID.
- `status`: only the approvals with this status, such as `~"pending"`.
- `page`: the number of the page, from 1. Default: 1.
- `per_page`: how many approvals a page has, at most 100. Default: 30.
""".
-type list_operation_approvals_options() :: #{
    resource => binary(),
    resource_instance => binary(),
    status => permitio_models:request_status(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(ACCESS_REQUEST_FILTERS, [
    {resource, text},
    {resource_instance_id, text},
    {role, text},
    {status, any_text},
    {tenant, text}
]).
-define(OPERATION_APPROVAL_FILTERS, [
    {resource, text},
    {resource_instance, text},
    {status, any_text}
]).

-doc """
Logs a user in to Permit Elements, in one tenant. Both are given by their keys or IDs.

It returns the URL to send the user to, and the tokens of the session. They log the user in, so do
not log them.

A login that the API refuses is not an error of the call. The reply then has `error` and
`error_code`, and no token, so check them before you use the URL.

What your login route returns to the browser depends on the login method there:

- `cookie`: a redirect to the URL.
- `bearer` and `header`: the JSON object `{"url": "..."}` with the URL.
- `supportsPrivateBrowser`: the same object with the `elements_token` as the `url`.

The environment is the one that the API key belongs to, and the scope of the client does not change
it. The key must belong to an environment, and have write or admin access.
""".
-spec login_as(permitio:client(), User :: binary(), Tenant :: binary()) ->
    {ok, permitio_models:elements_login()} | {error, permitio:error()}.
login_as(Client, User, Tenant) ->
    permitio_call:run(Client, #{
        operation => ~"elements_login_as",
        method => post,
        path => ~"/v2/auth/elements_login_as",
        body => fun(_) ->
            #{
                ~"user_id" => permitio_codec:to_json(string, User, ~"user"),
                ~"tenant_id" => permitio_codec:to_json(string, Tenant, ~"tenant")
            }
        end,
        reply => {model, elements_login}
    }).

-doc """
Returns the first page of the access requests that the user can see, as `list_access_requests/4`
does without options. Use the other function to give the `tenant` of the login.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_access_requests(permitio:client(), Config :: binary(), elements_token()) ->
    {ok, permitio_pages:page(permitio_models:access_request_list_item())}
    | {error, permitio:error()}.
list_access_requests(Client, Config, ElementsToken) ->
    list_access_requests(Client, Config, ElementsToken, #{}).

-doc """
Returns one page of the access requests that the user can see and that the options select.

A user with level 1 or 2 in the configuration sees the requests of other users too. A user with
level 3 sees only their own. Give the tenant that the user logged in to as `tenant`.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_access_requests(
    permitio:client(), Config :: binary(), elements_token(), list_access_requests_options()
) ->
    {ok, permitio_pages:page(permitio_models:access_request_list_item())}
    | {error, permitio:error()}.
list_access_requests(Client, Config, ElementsToken, Options) ->
    permitio_call:page(Client, list_access_requests_request(Config, ElementsToken, Options)).

-doc """
Returns an iterator over all access requests that the user can see, as `all_access_requests/4` does
without options. Read it with `m:permitio_pages`. Use the other function to give the `tenant` of the
login.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_access_requests(permitio:client(), Config :: binary(), elements_token()) ->
    permitio_pages:iterator(permitio_models:access_request_list_item()).
all_access_requests(Client, Config, ElementsToken) ->
    all_access_requests(Client, Config, ElementsToken, #{}).

-doc """
Returns an iterator over all access requests that the user can see and that the options select. Read
it with `m:permitio_pages`.

Give the tenant that the user logged in to as `tenant`. `list_access_requests/4` says which
requests a user can see. A wrong option is an error of the first page.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_access_requests(
    permitio:client(), Config :: binary(), elements_token(), list_access_requests_options()
) ->
    permitio_pages:iterator(permitio_models:access_request_list_item()).
all_access_requests(Client, Config, ElementsToken, Options) ->
    permitio_call:all(Client, list_access_requests_request(Config, ElementsToken, Options)).

list_access_requests_request(Config, ElementsToken, Options) ->
    #{
        operation => ~"list_elements_access_requests",
        method => get,
        path => ~"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}/access_requests",
        token => ElementsToken,
        args => #{elements_config_id => Config},
        options => {?ACCESS_REQUEST_FILTERS, Options},
        reply => {model, access_request_list_item}
    }.

-doc """
Returns an access request.

The API refuses this for a user who may not review the request, also for the one who made it.
`list_access_requests/4` returns the requests of that user.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec get_access_request(
    permitio:client(), Config :: binary(), elements_token(), Request :: binary()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
get_access_request(Client, Config, ElementsToken, Request) ->
    permitio_call:run(Client, #{
        operation => ~"get_elements_access_request",
        method => get,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/access_requests/{access_request_id}">>,
        token => ElementsToken,
        args => #{elements_config_id => Config, access_request_id => Request},
        reply => {model, access_request_read}
    }).

-doc """
Creates an access request for the user, and returns it.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create_access_request(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    permitio_models:access_request_user_create()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
create_access_request(Client, Config, ElementsToken, Request) ->
    permitio_call:run(Client, #{
        operation => ~"create_elements_access_request",
        method => post,
        path => ~"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}/access_requests",
        token => ElementsToken,
        args => #{elements_config_id => Config},
        body => {{model, access_request_user_create}, ~"request", Request},
        reply => {model, access_request_read}
    }).

-doc """
Changes the comment of a pending access request and the role that it asks for, and returns the
request after the change.

If the review has a role, `approve_access_request/5` then gives that role. Only a user who can
approve the request with that role can do this. A review without a comment removes the earlier
comment, here and when the request is approved or denied.

After a change of the role, `permitio_access_requests:list/3` no longer returns the request, and
approving it does not call the webhook of the configuration. `list_access_requests/4` still returns
it.

The kind of the error is `forbidden` if the user may not do this, or if the request is not pending.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec update_access_request_reviewer(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    Request :: binary(),
    permitio_models:access_request_review()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
update_access_request_reviewer(Client, Config, ElementsToken, Request, Review) ->
    permitio_call:run(Client, #{
        operation => ~"update_elements_access_request_reviewer",
        method => patch,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/access_requests/{access_request_id}/reviewer">>,
        token => ElementsToken,
        args => #{elements_config_id => Config, access_request_id => Request},
        body => {{model, access_request_review}, ~"review", Review},
        reply => {model, access_request_read}
    }).

-doc """
Approves an access request, and returns it after the change.

This gives the user who made it the role that they asked for, in the tenant or on the resource
instance of the request. To give another role, first change the request with
`update_access_request_reviewer/5`. A review with a `role` is refused here.

A reviewer is a user with level 1 in the configuration, or with level 2 if the role of the request
is not itself at level 1. The kind of the error is `forbidden` if the user may not do this, also for
their own request, or if the request is not pending.

After an error of the kind `connection`, `timeout` or `server`, the API may have approved it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec approve_access_request(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    Request :: binary(),
    permitio_models:access_request_review()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
approve_access_request(Client, Config, ElementsToken, Request, Review) ->
    permitio_call:run(Client, #{
        operation => ~"approve_elements_access_request",
        method => put,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/access_requests/{access_request_id}/approve">>,
        token => ElementsToken,
        %% The API refuses a request that is not pending any more.
        resend => if_refused,
        args => #{elements_config_id => Config, access_request_id => Request},
        body => {{model, access_request_review}, ~"review", Review},
        check => fun check_no_role/1,
        reply => {model, access_request_read}
    }).

check_no_role(#{~"role" := _}) ->
    permitio_codec:refuse(
        ~"review.role",
        <<"is ignored by the API here. Set it with ",
            "permitio_elements:update_access_request_reviewer/5 first">>
    );
check_no_role(_) ->
    ok.

-doc """
Denies an access request, and returns it after the change. The users who can approve it can also
deny it.

The kind of the error is `forbidden` if the user may not do this, or if the request is not pending.

After an error of the kind `connection`, `timeout` or `server`, the API may have denied it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec deny_access_request(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    Request :: binary(),
    permitio_models:access_request_review_deny()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
deny_access_request(Client, Config, ElementsToken, Request, Review) ->
    permitio_call:run(Client, #{
        operation => ~"deny_elements_access_request",
        method => put,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/access_requests/{access_request_id}/deny">>,
        token => ElementsToken,
        resend => if_refused,
        args => #{elements_config_id => Config, access_request_id => Request},
        body => {{model, access_request_review_deny}, ~"review", Review},
        reply => {model, access_request_read}
    }).

-doc """
Cancels an access request, and returns it after the change. Only the user who made it can do this.

The kind of the error is `forbidden` if the user may not do this, or if the request is not pending.

After an error of the kind `connection`, `timeout` or `server`, the API may have canceled it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec cancel_access_request(
    permitio:client(), Config :: binary(), elements_token(), Request :: binary()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
cancel_access_request(Client, Config, ElementsToken, Request) ->
    permitio_call:run(Client, #{
        operation => ~"cancel_elements_access_request",
        method => put,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/access_requests/{access_request_id}/cancel">>,
        token => ElementsToken,
        resend => if_refused,
        args => #{elements_config_id => Config, access_request_id => Request},
        reply => {model, access_request_read}
    }).

-doc """
Returns the first page of the operation approvals that the user can review, as
`list_operation_approvals/4` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_operation_approvals(permitio:client(), Config :: binary(), elements_token()) ->
    {ok, permitio_pages:page(permitio_models:operation_approval_list_item())}
    | {error, permitio:error()}.
list_operation_approvals(Client, Config, ElementsToken) ->
    list_operation_approvals(Client, Config, ElementsToken, #{}).

-doc """
Returns one page of the operation approvals that the user can review and that the options select, in
the tenant that the user logged in to.

It leaves out what the user asked for, unless they can review it too.

No function reads all pages, because a page can be empty before the last one. To read them all, set
`per_page`, and read the next page while the number of the page times `per_page` is less than the
`total_count` of the page.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_operation_approvals(
    permitio:client(), Config :: binary(), elements_token(), list_operation_approvals_options()
) ->
    {ok, permitio_pages:page(permitio_models:operation_approval_list_item())}
    | {error, permitio:error()}.
list_operation_approvals(Client, Config, ElementsToken, Options) ->
    permitio_call:page(Client, #{
        operation => ~"list_operation_approvals",
        method => get,
        path => ~"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}/operation_approval",
        token => ElementsToken,
        args => #{elements_config_id => Config},
        options => {?OPERATION_APPROVAL_FILTERS, Options},
        reply => {model, operation_approval_list_item}
    }).

-doc """
Returns an operation approval, to the user who asked for it or to a reviewer.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec get_operation_approval(
    permitio:client(), Config :: binary(), elements_token(), Approval :: binary()
) ->
    {ok, permitio_models:operation_approval_read()} | {error, permitio:error()}.
get_operation_approval(Client, Config, ElementsToken, Approval) ->
    permitio_call:run(Client, #{
        operation => ~"get_operation_approval",
        method => get,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/operation_approval/{operation_approval_id}">>,
        token => ElementsToken,
        args => #{elements_config_id => Config, operation_approval_id => Approval},
        reply => {model, operation_approval_read}
    }).

-doc """
Creates an operation approval for the user, and returns it.

If the resource instance does not exist, the API creates it, with a random key if the details name
no instance.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create_operation_approval(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    permitio_models:operation_approval_user_create()
) ->
    {ok, permitio_models:operation_approval_read()} | {error, permitio:error()}.
create_operation_approval(Client, Config, ElementsToken, Approval) ->
    permitio_call:run(Client, #{
        operation => ~"create_operation_approval",
        method => post,
        path => ~"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}/operation_approval",
        token => ElementsToken,
        args => #{elements_config_id => Config},
        body => {{model, operation_approval_user_create}, ~"approval", Approval},
        reply => {model, operation_approval_read}
    }).

-doc """
Changes the comment of a pending operation approval, and returns the approval after the change. Only
a reviewer can do this.

The kind of the error is `forbidden` if the user may not do this, or if the approval is not pending.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec update_operation_approval_reviewer(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    Approval :: binary(),
    permitio_models:operation_approval_review()
) ->
    {ok, permitio_models:operation_approval_read()} | {error, permitio:error()}.
update_operation_approval_reviewer(Client, Config, ElementsToken, Approval, Review) ->
    permitio_call:run(Client, #{
        operation => ~"update_operation_approval_reviewer",
        method => patch,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/operation_approval/{operation_approval_id}/reviewer">>,
        token => ElementsToken,
        args => #{elements_config_id => Config, operation_approval_id => Approval},
        body => {{model, operation_approval_review}, ~"review", Review},
        reply => {model, operation_approval_read}
    }).

-doc """
Approves an operation approval, and returns it after the change.

This gives the user who asked for it the role `_Approved_` on the resource instance. The user keeps
the role until it is unassigned.

A reviewer is a user with the role `_Reviewer_` on the resource instance. The kind of the error is
`forbidden` if the user may not do this, also for their own approval, or if the approval is not
pending.

After an error of the kind `connection`, `timeout` or `server`, the API may have approved it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec approve_operation_approval(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    Approval :: binary(),
    permitio_models:operation_approval_review()
) ->
    {ok, permitio_models:operation_approval_read()} | {error, permitio:error()}.
approve_operation_approval(Client, Config, ElementsToken, Approval, Review) ->
    permitio_call:run(Client, #{
        operation => ~"approve_operation_approval",
        method => put,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/operation_approval/{operation_approval_id}/approve">>,
        token => ElementsToken,
        resend => if_refused,
        args => #{elements_config_id => Config, operation_approval_id => Approval},
        body => {{model, operation_approval_review}, ~"review", Review},
        reply => {model, operation_approval_read}
    }).

-doc """
Denies an operation approval, and returns it after the change. The users who can approve it can also
deny it.

The kind of the error is `forbidden` if the user may not do this, or if the approval is not pending.

After an error of the kind `connection`, `timeout` or `server`, the API may have denied it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec deny_operation_approval(
    permitio:client(),
    Config :: binary(),
    elements_token(),
    Approval :: binary(),
    permitio_models:operation_approval_review()
) ->
    {ok, permitio_models:operation_approval_read()} | {error, permitio:error()}.
deny_operation_approval(Client, Config, ElementsToken, Approval, Review) ->
    permitio_call:run(Client, #{
        operation => ~"deny_operation_approval",
        method => put,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/operation_approval/{operation_approval_id}/deny">>,
        token => ElementsToken,
        resend => if_refused,
        args => #{elements_config_id => Config, operation_approval_id => Approval},
        body => {{model, operation_approval_review}, ~"review", Review},
        reply => {model, operation_approval_read}
    }).

-doc """
Cancels an operation approval, and returns it after the change. Only the user who asked for it can
do this.

The kind of the error is `forbidden` if the user may not do this, or if the approval is not pending.

After an error of the kind `connection`, `timeout` or `server`, the API may have canceled it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec cancel_operation_approval(
    permitio:client(), Config :: binary(), elements_token(), Approval :: binary()
) ->
    {ok, permitio_models:operation_approval_read()} | {error, permitio:error()}.
cancel_operation_approval(Client, Config, ElementsToken, Approval) ->
    permitio_call:run(Client, #{
        operation => ~"cancel_operation_approval",
        method => put,
        path =>
            <<"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
                "/operation_approval/{operation_approval_id}/cancel">>,
        token => ElementsToken,
        resend => if_refused,
        args => #{elements_config_id => Config, operation_approval_id => Approval},
        reply => {model, operation_approval_read}
    }).
