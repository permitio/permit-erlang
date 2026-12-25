-module(relationship_tuples_example).
-moduledoc """
Puts documents into a folder, lists what the folder holds, and takes the documents out again.

The environment needs the resources `folder` and `document` with the relation `parent` of `document`
to `folder`, and in one tenant the folder `reports` and the documents `report-7` and `report-8`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    %% The folder is the parent of the document.
    First = #{
        subject => ~"folder:reports", relation => ~"parent", object_key => ~"document:report-7"
    },
    Second = First#{object_key := ~"document:report-8"},
    {ok, #{tenant := Tenant}} = permitio_relationship_tuples:create(Permit, First),
    io:format("report-7 is in the folder, in the tenant ~ts~n", [Tenant]),
    %% The tuple that exists already stays as it is.
    ok = permitio_relationship_tuples:bulk_create(Permit, [First, Second]),

    InFolder = #{subject => ~"folder:reports", relation => ~"parent"},
    {ok, Tuples} = permitio_pages:to_list(permitio_relationship_tuples:all(Permit, InFolder)),
    [io:format("~ts is in ~ts~n", [O, S]) || #{object_key := O, subject := S} <- Tuples],

    %% Only the detailed list has a total count.
    {ok, #{total_count := Total}} =
        permitio_relationship_tuples:list_detailed(Permit, InFolder#{per_page => 1}),
    io:format("the folder holds ~p documents~n", [Total]),

    ok = permitio_relationship_tuples:delete(Permit, First),
    permitio_relationship_tuples:bulk_delete(Permit, [First, Second]).
