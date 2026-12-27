-module(permitio_pages).
-moduledoc """
Reads all items of a list, one page at a time.

A list that comes in pages has a second function, which returns an iterator over all of them:

```erlang
Iterator = permitio_users:all(Client, #{role => ~"editor"}),
{ok, Count} = permitio_pages:fold(fun(_User, Sum) -> Sum + 1 end, 0, Iterator).
```

An iterator is a value. Reading it twice sends the requests twice, and each page is a call with its
own time limit. Objects that are created or deleted while you read can be missed or come twice.
""".

-export([next/1, fold/3, to_list/1]).
-export([iterator/2]).
-export_type([iterator/1, page/1]).

-doc """
One page of a list.

- `items`: the items in the order of the server. A page after the last one has none.
- `total_count`: how many items all pages have. `null` if the server does not say it.
- `page_count`: how many pages there are. `null` if the server does not say it.
""".
-type page(Item) :: #{
    items := [Item],
    total_count := non_neg_integer() | null,
    page_count := non_neg_integer() | null
}.

-doc "All items of a list. Making one sends nothing; reading it does.".
-opaque iterator(Item) :: #{
    read := reader(Item),
    page := pos_integer(),
    before := [Item],
    repeated := boolean()
}.

-type reader(Item) :: fun((pos_integer()) -> {ok, page(Item)} | {error, permitio:error()}).

-doc false.
-spec iterator(reader(Item), First :: pos_integer()) -> iterator(Item).
iterator(Read, First) ->
    #{read => Read, page => First, before => [], repeated => false}.

-doc """
Returns the items of the next page, and the iterator for those after it.

```erlang
case permitio_pages:next(Iterator) of
    {ok, Users, Rest} -> work(Users, Rest);
    done -> ok;
    {error, #{message := Message}} -> {error, Message}
end.
```

After an error, call it with the same iterator to ask for the same page again.
""".
-spec next(iterator(Item)) -> {ok, [Item], iterator(Item)} | done | {error, permitio:error()}.
next(#{read := Read, page := Number, before := Before, repeated := Repeated} = Iterator) ->
    case Read(Number) of
        {ok, #{items := []}} ->
            done;
        %% A server that ignores the number of the page would go on forever.
        {ok, #{items := Before}} when Repeated ->
            done;
        {ok, #{items := Before}} ->
            next(Iterator#{page := Number + 1, repeated := true});
        {ok, #{items := Items}} ->
            {ok, Items, Iterator#{page := Number + 1, before := Items, repeated := false}};
        {error, Error} ->
            {error, Error}
    end.

-doc """
Calls a function with each item and the result so far, as `lists:foldl/3` does.

It holds one page at a time. After an error it returns only the error. To keep what was read before
it, use `next/1`.
""".
-spec fold(fun((Item, Acc) -> Acc), Acc, iterator(Item)) -> {ok, Acc} | {error, permitio:error()}.
fold(Fun, Acc, Iterator) ->
    case next(Iterator) of
        {ok, Items, Rest} -> fold(Fun, lists:foldl(Fun, Acc, Items), Rest);
        done -> {ok, Acc};
        {error, Error} -> {error, Error}
    end.

-doc "Reads every page and returns the items in one list. For long lists, use `fold/3`.".
-spec to_list(iterator(Item)) -> {ok, [Item]} | {error, permitio:error()}.
to_list(Iterator) ->
    maybe
        {ok, Items} ?= fold(fun(Item, Acc) -> [Item | Acc] end, [], Iterator),
        {ok, lists:reverse(Items)}
    end.
