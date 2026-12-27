-module(resource_relations_example).
-moduledoc """
Says that a document can be the parent of a comment.

The environment needs the resources `document` and `comment`.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    %% The relation belongs to the comment, and names the document as its subject.
    {ok, _} = permitio_resource_relations:create(Permit, ~"comment", #{
        key => ~"parent", name => ~"Parent", subject_resource => ~"document"
    }),
    {ok, #{subject_resource := Subject}} =
        permitio_resource_relations:get(Permit, ~"comment", ~"parent"),
    io:format("the parent of a comment is a ~ts~n", [Subject]),

    {ok, #{total_count := Total}} =
        permitio_resource_relations:list(Permit, ~"comment", #{per_page => 1}),
    io:format("a comment has ~p relations~n", [Total]),
    {ok, Relations} = permitio_pages:to_list(permitio_resource_relations:all(Permit, ~"comment")),
    [
        io:format("~ts: ~ts~n", [Key, Resource])
     || #{key := Key, subject_resource := Resource} <- Relations
    ],

    %% Relationship tuples and role derivations that use the relation are deleted with it.
    permitio_resource_relations:delete(Permit, ~"comment", ~"parent").
