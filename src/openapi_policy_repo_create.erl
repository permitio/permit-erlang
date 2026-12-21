-module(openapi_policy_repo_create).

-export([encode/1]).

-export_type([openapi_policy_repo_create/0]).

-type openapi_policy_repo_create() ::
    #{
        'key' := binary(),
        'url' := binary(),
        'main_branch_name' => binary(),
        'credentials' := openapi_ssh_auth_data:openapi_ssh_auth_data(),
        'activate_when_validated' => boolean()
    }.

-spec encode(openapi_policy_repo_create()) -> map().
encode(#{'key' := _, 'url' := _, 'credentials' := _} = Value) ->
    maps:with(
        ['key', 'url', 'main_branch_name', 'credentials', 'activate_when_validated'], Value
    ).
