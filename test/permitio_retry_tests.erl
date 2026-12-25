-module(permitio_retry_tests).

-include_lib("eunit/include/eunit.hrl").

-define(RULES, [if_failed, if_failed_or_conflict, if_refused, never]).
-define(NOW, 1767323045).

%%% What is sent again

each_rule_sends_its_failures_again_test_() ->
    [
        {lists:flatten(io_lib:format("~p after ~p", [Rule, Failure])), fun() ->
            Expected =
                case lists:member(Rule, Rules) of
                    true -> again;
                    false -> stop
                end,
            ?assertEqual(Expected, decision(next(Rule, Failure, first())))
        end}
     || {Rules, Failures} <- [
            {[if_failed, if_failed_or_conflict, if_refused], [status(429)]},
            {[if_failed, if_failed_or_conflict], [
                status(500),
                status(502),
                status(503),
                status(504),
                {error, {not_sent, econnrefused}},
                {error, {not_sent, nxdomain}},
                {error, {not_sent, proxy_refused}},
                {error, {sent, closed}},
                {error, {sent, econnreset}}
            ]},
            {[if_failed_or_conflict], [status(409)]},
            {[], [
                status(302),
                status(400),
                status(401),
                status(403),
                status(404),
                status(408),
                status(422),
                status(424),
                status(501),
                status(505),
                {error, timeout},
                {error, {not_sent, stopped}},
                {error, {sent, stopped}},
                {error, {not_sent, proxy_wants_a_login}},
                {error, {unreadable, bad_chunk, 200}},
                {error, {unreadable, not_http, none}}
            ]}
        ],
        Failure <- Failures,
        Rule <- ?RULES
    ].

%% The first attempt may have made the object, so the server needs a moment to answer for it.
sends_again_after_a_conflict_with_an_earlier_attempt_test_() ->
    [
        {lists:flatten(io_lib:format("~p", [Failure])), fun() ->
            {again, _, Second} = next(if_failed, Failure, first()),
            ?assertEqual(Expected, decision(next(if_failed, status(409), Second)))
        end}
     || {Expected, Failures} <- [
            {again, [status(500), status(503), {error, {sent, closed}}]},
            {stop, [status(429), {error, {not_sent, econnrefused}}]}
        ],
        Failure <- Failures
    ].

an_unclear_attempt_stays_unclear_test() ->
    {again, _, Second} = next(if_failed, status(502), first()),
    ?assertEqual(#{attempt => 2, unclear => true}, Second),
    {again, _, Third} = next(if_failed, status(429), Second),
    ?assertEqual(#{attempt => 3, unclear => true}, Third).

stops_after_the_last_attempt_test_() ->
    [
        ?_assertEqual(
            Expected, decision(next(if_failed, status(503), State, #{max_retries => Max}))
        )
     || {Max, Attempt, Expected} <- [{0, 1, stop}, {2, 2, again}, {2, 3, stop}],
        State <- [#{attempt => Attempt, unclear => false}]
    ].

%%% Waits

waits_a_random_time_that_doubles_test_() ->
    [
        {lists:flatten(io_lib:format("attempt ~p", [Attempt])), fun() ->
            State = #{attempt => Attempt, unclear => false},
            Limits = #{max_retries => 100, max_backoff => 2000},
            Waits = [
                Wait
             || _ <- lists:seq(1, 500),
                {again, Wait, _} <- [next(if_failed, status(503), State, Limits)]
            ],
            ?assertEqual(500, length(Waits)),
            ?assert(lists:min(Waits) >= 0),
            ?assert(lists:max(Waits) =< Longest),
            ?assert(lists:max(Waits) > Longest div 2)
        end}
     || {Attempt, Longest} <- [{1, 200}, {2, 400}, {3, 800}, {4, 1600}, {5, 2000}, {100, 2000}]
    ].

waits_as_long_as_the_server_asks_test_() ->
    [
        {Title, fun() ->
            Limits = #{max_backoff => 1},
            Answer = {ok, #{status => 429, headers => #{~"retry-after" => Header}, body => ~""}},
            case next(if_refused, Answer, first(), Limits) of
                stop -> ?assertEqual(stop, Expected);
                {again, Wait, _} -> ?assertEqual(Expected, Wait)
            end
        end}
     || {Title, Header, Expected} <- [
            {"seconds", ~"7", 7000},
            {"longest", ~"60", 60000},
            {"too long", ~"61", stop},
            {"date that is over", ~"Fri, 02 Jan 2026 03:04:05 GMT", 0},
            {"date far away", ~"Fri, 02 Jan 2099 03:04:05 GMT", stop}
        ]
    ].

a_header_that_cannot_be_read_is_ignored_test() ->
    Answer = {ok, #{status => 503, headers => #{~"retry-after" => ~"soon"}, body => ~""}},
    {again, Wait, _} = next(if_failed, Answer, first(), #{max_backoff => 1}),
    ?assert(Wait =< 1).

does_not_wait_until_the_time_limit_test_() ->
    [
        ?_assertEqual(
            Expected, decision(next(if_refused, Answer, first(), #{deadline => Deadline}))
        )
     || {Left, Expected} <- [{5000, {late, 5000}}, {60000, again}],
        Deadline <- [erlang:monotonic_time(millisecond) + Left],
        Answer <- [{ok, #{status => 429, headers => #{~"retry-after" => ~"5"}, body => ~""}}]
    ].

only_a_failure_that_may_be_sent_again_can_be_late_test_() ->
    [
        {lists:flatten(io_lib:format("~p after ~p", [Rule, Failure])), fun() ->
            Limits = #{deadline => erlang:monotonic_time(millisecond), max_backoff => 0},
            ?assertEqual(Expected, next(Rule, Failure, first(), Limits))
        end}
     || {Rule, Failure, Expected} <- [
            {if_failed, status(503), {late, 0}},
            {if_failed, {error, {sent, closed}}, {late, 0}},
            {if_refused, status(503), stop},
            {if_failed, status(401), stop},
            {if_failed, {error, timeout}, stop}
        ]
    ].

%%% The header Retry-After

reads_the_wait_of_a_header_test_() ->
    [
        ?_assertEqual(Wait, permitio_retry:retry_after(Header, ?NOW))
     || {Header, Wait} <- [
            {~"7", 7000},
            {~"0", 0},
            {~"007", 7000},
            {~"3600", 3600000},
            {~"Fri, 02 Jan 2026 03:04:05 GMT", 0},
            {~"Fri, 02 Jan 2026 03:04:15 GMT", 10000},
            {~"Fri, 2 Jan 2026 03:04:15 GMT", 10000},
            {~"Sat, 03 Jan 2026 03:04:05 GMT", 86400000},
            {~"Sun, 28 Feb 2027 00:00:00 GMT", 36449755000},
            {~"Thu, 01 Jan 1970 00:00:00 GMT", 0},
            {~"", none},
            {~"-1", none},
            {~"1.5", none},
            {~"7 ", none},
            {~"7\n", none},
            {~"soon", none},
            {~"99999999999999999999", none},
            {<<16#667/utf8>>, none},
            {~"Fri, 02 Jan 2026 03:04:15 GMT\n", none},
            {~"Fri, 02 Jan 2026 03:04:15 CET", none},
            {~"Fri, 02 Jan 2026 03:04:15", none},
            {~"Fri, 02 Foo 2026 03:04:15 GMT", none},
            {~"Mon, 30 Feb 2026 03:04:15 GMT", none},
            {~"Fri, 02 Jan 2026 24:00:00 GMT", none},
            {~"Fri, 02 Jan 2026 10:75:00 GMT", none},
            {~"Fri, 02 Jan 2026 10:00:61 GMT", none},
            {~"2026-01-02T03:04:15Z", none}
        ]
    ].

decision({again, _, _}) -> again;
decision(Other) -> Other.

next(Rule, Result, State) ->
    next(Rule, Result, State, #{}).

next(Rule, Result, State, Limits) ->
    Usual = #{
        max_retries => 2,
        max_backoff => 2000,
        deadline => erlang:monotonic_time(millisecond) + 3_600_000
    },
    permitio_retry:next(Rule, Result, State, maps:merge(Usual, Limits)).

first() ->
    #{attempt => 1, unclear => false}.

status(Status) ->
    {ok, #{status => Status, headers => #{}, body => ~""}}.
