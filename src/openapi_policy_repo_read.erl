-module(openapi_policy_repo_read).

-export([encode/1]).

-export_type([openapi_policy_repo_read/0]).

-type openapi_policy_repo_read() ::
    #{
        'id' := binary(),
        'status' := openapi_policy_repo_status:openapi_policy_repo_status(),
        'key' := binary(),
        'url' := binary(),
        'main_branch_name' => binary(),
        'credentials' := openapi_ssh_auth_data:openapi_ssh_auth_data(),
        'activate_when_validated' => boolean()
    }.

-spec encode(openapi_policy_repo_read()) -> map().
encode(#{'id' := _, 'status' := _, 'key' := _, 'url' := _, 'credentials' := _} = Value) ->
    maps:with(
        [
            'id',
            'status',
            'key',
            'url',
            'main_branch_name',
            'credentials',
            'activate_when_validated'
        ],
        Value
    ).
