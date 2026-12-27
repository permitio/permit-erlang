-module(permitio_pages_tests).

-include_lib("eunit/include/eunit.hrl").

-define(FAILURE, #{kind => server, operation => ~"list_users", message => ~"list_users: broken"}).

reads_until_a_page_is_empty_test_() ->
    [
        {Title, fun() ->
            {Iterator, Asked} = iterator(1, pages(Content)),
            ?assertEqual({ok, Items}, permitio_pages:to_list(Iterator)),
            ?assertEqual(Pages, Asked())
        end}
     || {Title, Content, Items, Pages} <- [
            {"an empty list", [], [], [1]},
            {"one page", [[a, b]], [a, b], [1, 2]},
            {"past a short page", [[a, b], [c], [d]], [a, b, c, d], [1, 2, 3, 4]},
            {"past one page that repeats", [[a], [a], [b], [b], [c]], [a, b, c], [1, 2, 3, 4, 5, 6]}
        ]
    ].

starts_at_the_given_page_test() ->
    {Iterator, Asked} = iterator(2, pages([[a], [b], [c]])),
    ?assertEqual({ok, [b, c]}, permitio_pages:to_list(Iterator)),
    ?assertEqual([2, 3, 4], Asked()).

does_not_end_at_the_counts_test() ->
    {Iterator, _} = iterator(1, fun
        (Number) when Number < 3 -> {ok, page([Number], #{total_count => 1, page_count => 1})};
        (_) -> {ok, page([], #{total_count => 1, page_count => 1})}
    end),
    ?assertEqual({ok, [1, 2]}, permitio_pages:to_list(Iterator)).

ends_when_a_page_comes_a_third_time_test_() ->
    [
        {Title, fun() ->
            {Iterator, Asked} = iterator(1, fun(_) -> {ok, page([Make(), b], #{})} end),
            {ok, [First, b]} = permitio_pages:to_list(Iterator),
            ?assertEqual(permitio:reveal(Make()), permitio:reveal(First)),
            ?assertEqual([1, 2, 3], Asked())
        end}
     || {Title, Make} <- [
            {"with plain values", fun() -> #{key => ~"a"} end},
            {"with hidden values", fun() -> #{email => permitio_hidden:wrap(~"a@b.c")} end}
        ]
    ].

asks_for_a_page_only_when_it_is_read_test() ->
    {Iterator, Asked} = iterator(1, pages([[a, b], [c]])),
    ?assertEqual([], Asked()),
    {ok, [a, b], Rest} = permitio_pages:next(Iterator),
    ?assertEqual([1], Asked()),
    {ok, [c], Last} = permitio_pages:next(Rest),
    ?assertEqual(done, permitio_pages:next(Last)),
    ?assertEqual(done, permitio_pages:next(Last)),
    {ok, [a, b], _} = permitio_pages:next(Iterator),
    ?assertEqual([1, 2, 3, 3, 1], Asked()).

asks_for_the_same_page_again_after_an_error_test() ->
    {Iterator, Asked} = iterator(1, fun(Number) ->
        case {Number, get(failed)} of
            {2, undefined} ->
                put(failed, true),
                {error, ?FAILURE};
            _ ->
                (pages([[a], [b]]))(Number)
        end
    end),
    {ok, [a], Rest} = permitio_pages:next(Iterator),
    ?assertEqual({error, ?FAILURE}, permitio_pages:next(Rest)),
    ?assertMatch({ok, [b], _}, permitio_pages:next(Rest)),
    ?assertEqual([1, 2, 2], Asked()),
    true = erase(failed).

folds_from_the_first_item_test() ->
    {Iterator, _} = iterator(1, pages([[a, b], [c]])),
    ?assertEqual(
        {ok, [c, b, a]}, permitio_pages:fold(fun(Item, Acc) -> [Item | Acc] end, [], Iterator)
    ).

returns_the_error_of_a_page_test() ->
    {Iterator, _} = iterator(1, fun
        (1) -> {ok, page([a], #{})};
        (2) -> {error, ?FAILURE}
    end),
    ?assertEqual({error, ?FAILURE}, permitio_pages:to_list(Iterator)),
    ?assertEqual({error, ?FAILURE}, permitio_pages:fold(fun(_, N) -> N + 1 end, 0, Iterator)).

%% An iterator, and a function that tells which pages it asked for.
iterator(First, Read) ->
    Asked = make_ref(),
    put(Asked, []),
    Iterator = permitio_pages:iterator(
        fun(Number) ->
            put(Asked, [Number | get(Asked)]),
            Read(Number)
        end,
        First
    ),
    {Iterator, fun() -> lists:reverse(get(Asked)) end}.

pages(Content) ->
    fun(Number) ->
        Items =
            case Number =< length(Content) of
                true -> lists:nth(Number, Content);
                false -> []
            end,
        {ok, page(Items, #{})}
    end.

page(Items, Counts) ->
    maps:merge(#{items => Items, total_count => null, page_count => null}, Counts).
