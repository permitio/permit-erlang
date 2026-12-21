-module(openapi_invite_read).

-export([encode/1]).

-export_type([openapi_invite_read/0]).

-type openapi_invite_read() ::
    #{
        'email' := binary(),
        'role' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'invite_code' := binary(),
        'created_at' := binary(),
        'status' := openapi_invite_status:openapi_invite_status(),
        'failed_reason' => binary()
    }.

-spec encode(openapi_invite_read()) -> map().
encode(
    #{
        'email' := _,
        'role' := _,
        'id' := _,
        'organization_id' := _,
        'invite_code' := _,
        'created_at' := _,
        'status' := _
    } = Value
) ->
    maps:with(
        [
            'email',
            'role',
            'id',
            'organization_id',
            'invite_code',
            'created_at',
            'status',
            'failed_reason'
        ],
        Value
    ).
