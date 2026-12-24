-module(permitio).
-moduledoc "The client for Permit.io, its permission checks, and the types that all modules share.".

-export([reveal/1]).
-export_type([hidden/1, json/0]).

-doc """
A credential or personal data in a reply. No print, log or crash report shows the value.

Call it to read the value: `Email()`. `reveal/1` opens all of them in a reply. A hidden value can go
into a request as it is.

Do not store it, and do not send it to another node: once a changed version of this package was
loaded, calling an old hidden value can fail. Store what `reveal/1` returns.
""".
-type hidden(Value) :: fun(() -> Value).

-doc "A JSON value in a reply. The names in its objects are binaries.".
-type json() :: null | boolean() | number() | binary() | [json()] | #{binary() => json()}.

-doc """
Opens every hidden value in a reply, or in a part of one.

```erlang
{ok, User} = permitio_users:get(Client, ~"alice"),
#{email := Email, attributes := Attributes} = permitio:reveal(User).
```

It opens functions without arguments in maps and lists at every depth, and leaves everything else as
it is, so a term without hidden values comes back unchanged.
""".
-spec reveal(term()) -> term().
reveal(Value) ->
    permitio_hidden:reveal(Value).
