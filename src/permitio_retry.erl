-module(permitio_retry).
-moduledoc false.
%% What is sent again, and after which wait.

-export([next/4, retry_after/2]).
-export_type([rule/0, state/0, result/0, limits/0]).

%% `if_failed` is for a call that does no harm if it runs twice. A 409 after an attempt that may
%% have done the work is sent again too. `if_refused` is for a call that must not run twice.
-type rule() :: if_failed | if_refused | if_failed_or_conflict | never.
-type result() :: {ok, permitio_http:response()} | {error, permitio_http:failure()}.

%% `unclear`: an earlier attempt of this call may have done the work.
-type state() :: #{attempt := pos_integer(), unclear := boolean()}.
%% The deadline is a time of erlang:monotonic_time(millisecond).
-type limits() :: #{
    max_retries := non_neg_integer(),
    max_backoff := pos_integer(),
    deadline := integer(),
    _ => _
}.

-define(FIRST_BACKOFF, 200).
%% The largest backoff that a client can have is far below 200 ms * 2^20.
-define(MAX_DOUBLINGS, 20).
-define(MAX_RETRY_AFTER, 60000).
%% Seconds from the year 0 to 1970, as `calendar` counts them.
-define(EPOCH, 62167219200).

%% Takes the state of the attempt that gave this result, and returns the state of the next one.
%% `late`: it could be sent again, but the time is over before the wait is.
-spec next(rule(), result(), state(), limits()) ->
    {again, WaitMs :: non_neg_integer(), state()} | {late, WaitMs :: non_neg_integer()} | stop.
next(Rule, Result, #{attempt := Attempt, unclear := Unclear}, Limits) ->
    #{max_retries := MaxRetries, max_backoff := MaxBackoff, deadline := Deadline} = Limits,
    maybe
        true ?= Attempt =< MaxRetries andalso may_resend(Rule, Result, Unclear),
        {ok, Wait} ?= wait(Result, Attempt, MaxBackoff),
        case Wait < Deadline - erlang:monotonic_time(millisecond) of
            true ->
                Next = #{attempt => Attempt + 1, unclear => Unclear orelse is_unclear(Result)},
                {again, Wait, Next};
            false ->
                {late, Wait}
        end
    else
        false -> stop;
        too_long -> stop
    end.

may_resend(never, _, _) ->
    false;
may_resend(_, {ok, #{status := 429}}, _) ->
    true;
may_resend(if_refused, _, _) ->
    false;
may_resend(Rule, {ok, #{status := 409}}, Unclear) ->
    Rule =:= if_failed_or_conflict orelse Unclear;
may_resend(_, {ok, #{status := Status}}, _) ->
    lists:member(Status, [500, 502, 503, 504]);
may_resend(_, {error, {Stage, Reason}}, _) when Stage =:= sent; Stage =:= not_sent ->
    not lists:member(Reason, [stopped, proxy_wants_a_login]);
may_resend(_, {error, _}, _) ->
    false.

is_unclear({ok, #{status := Status}}) -> Status >= 500;
is_unclear({error, {sent, _}}) -> true;
is_unclear({error, _}) -> false.

wait({ok, #{headers := #{~"retry-after" := Header}}}, Attempt, MaxBackoff) ->
    case retry_after(Header, erlang:system_time(second)) of
        none -> {ok, backoff(Attempt, MaxBackoff)};
        Wait when Wait =< ?MAX_RETRY_AFTER -> {ok, Wait};
        _ -> too_long
    end;
wait(_, Attempt, MaxBackoff) ->
    {ok, backoff(Attempt, MaxBackoff)}.

%% Random from 0, so that many clients don't come back at the same time.
backoff(Attempt, MaxBackoff) ->
    Longest = min(MaxBackoff, ?FIRST_BACKOFF bsl min(Attempt - 1, ?MAX_DOUBLINGS)),
    rand:uniform(Longest + 1) - 1.

%% Milliseconds from now, or `none` if the header is neither a number of seconds nor a date.
-spec retry_after(Header :: binary(), NowSeconds :: integer()) -> non_neg_integer() | none.
retry_after(Header, Now) ->
    case re:run(Header, ~"^[0-9]{1,18}$", [{capture, none}, dollar_endonly]) of
        match -> binary_to_integer(Header) * 1000;
        nomatch -> until(Header, Now)
    end.

until(Date, Now) ->
    Pattern = [
        ~"^[A-Z][a-z]{2}, (\\d\\d?) ([A-Z][a-z]{2}) (\\d{4}) ",
        ~"([01]\\d|2[0-3]):([0-5]\\d):([0-5]\\d) GMT$"
    ],
    maybe
        {match, [Day, Name | Numbers]} ?=
            re:run(Date, Pattern, [{capture, all_but_first, binary}, dollar_endonly]),
        [Year, Hour, Minute, Second] = [binary_to_integer(Number) || Number <- Numbers],
        {At, _} ?= binary:match(~"JanFebMarAprMayJunJulAugSepOctNovDec", Name),
        YearMonthDay = {Year, At div 3 + 1, binary_to_integer(Day)},
        true ?= calendar:valid_date(YearMonthDay),
        Then = calendar:datetime_to_gregorian_seconds({YearMonthDay, {Hour, Minute, Second}}),
        max(0, Then - ?EPOCH - Now) * 1000
    else
        _ -> none
    end.
