-module(permitio_proxy_configs).
-moduledoc """
The proxy configs of an environment: the services that the Permit proxy sends requests to.
""".

-export_type([secret/0]).

-doc """
What the proxy adds to a request, so that the service accepts it.

- `{bearer, Token}`: a bearer token.
- `{basic, User, Password}`: a user name and a password.
- `{headers, Headers}`: headers by name.

A reply has the text or the map of the API: the token, `user:password`, or the headers. A request
can have this form too, together with the field `auth_mechanism`.
""".
-type secret() ::
    {bearer, binary()}
    | {basic, User :: binary(), Password :: binary()}
    | {headers, #{binary() => binary()}}
    | binary()
    | #{binary() => binary()}.
