-module(condition_sets_example).
-moduledoc """
Creates a set of users, a smaller set under it and a set of documents, and deletes them again.

The environment needs the resource `document` with the attributes `confidential` and `draft`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    ok = sets_of_users(Permit),
    set_of_documents(Permit).

sets_of_users(Permit) ->
    {ok, #{id := StaffId}} = permitio_condition_sets:create(Permit, #{
        key => ~"staff",
        name => ~"Staff",
        type => ~"userset",
        conditions => where(~"user.email", #{contains => ~"@example.com"})
    }),
    %% This set holds the users that also match the set above it, which is given by its ID.
    {ok, _} = permitio_condition_sets:create(Permit, #{
        key => ~"support",
        name => ~"Support",
        type => ~"userset",
        parent_id => StaffId,
        conditions => where(~"user.email", #{contains => ~"support"})
    }),
    {ok, Above} = permitio_condition_sets:ancestors(Permit, ~"support"),
    io:format("support is under ~p~n", [[Key || #{key := Key} <- Above]]),
    {ok, Below} = permitio_condition_sets:descendants(Permit, ~"staff"),
    io:format("without staff, these sets are gone too: ~p~n", [[Key || #{key := Key} <- Below]]),
    permitio_condition_sets:delete(Permit, ~"staff").

set_of_documents(Permit) ->
    {ok, _} = permitio_condition_sets:create(Permit, #{
        key => ~"open_documents",
        name => ~"Open documents",
        type => ~"resourceset",
        resource_id => ~"document",
        conditions => where(~"resource.confidential", #{equals => false})
    }),
    %% These conditions replace the ones from before.
    {ok, _} = permitio_condition_sets:update(Permit, ~"open_documents", #{
        conditions => where(~"resource.draft", #{equals => false})
    }),
    %% The API stores some conditions that it cannot apply, and names the problem later.
    {ok, #{render_issue := Issue}} = permitio_condition_sets:get(Permit, ~"open_documents"),
    io:format("a problem with the conditions: ~p~n", [Issue]),
    {ok, Sets} = permitio_pages:to_list(
        permitio_condition_sets:all(Permit, #{type => ~"resourceset"})
    ),
    io:format("sets of resources: ~p~n", [[Key || #{key := Key} <- Sets]]),
    permitio_condition_sets:delete(Permit, ~"open_documents").

%% The conditions that one attribute passes one test.
where(Attribute, Test) ->
    #{allOf => [#{allOf => [#{Attribute => Test}]}]}.
