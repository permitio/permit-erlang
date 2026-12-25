-module(permitio_hidden).
-moduledoc false.
%% A value that no print shows. It is a function, because a map cannot choose how it prints.

-export([wrap/1, reveal/1]).
-export_type([hidden/1]).

-type hidden(Value) :: fun(() -> Value).

-spec wrap(Value) -> hidden(Value).
wrap(Value) ->
    fun() -> Value end.

%% Opens each hidden value of a term. A function that returns another function stays one.
-spec reveal(term()) -> term().
reveal(Value) when is_function(Value, 0) ->
    case Value() of
        Again when is_function(Again) -> Again;
        Opened -> reveal(Opened)
    end;
reveal(Value) when is_map(Value) ->
    maps:map(fun(_, Item) -> reveal(Item) end, Value);
%% The guard is false for an improper list, which stays as it is and is refused later.
reveal(Value) when length(Value) >= 0 ->
    [reveal(Item) || Item <- Value];
reveal(Value) ->
    Value.
