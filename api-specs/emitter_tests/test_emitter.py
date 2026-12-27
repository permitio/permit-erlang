"""Tests of the types and the tables that the emitter writes."""

import unittest
from typing import Any

import emitter

from emitter_tests.small_ir import (
    ANY,
    STRING,
    TABLES,
    TYPES,
    body,
    doc,
    emit,
    enum,
    field,
    model,
    operation,
    rows,
    types,
)

TEXT_OR_LIST = {
    "kind": "union",
    "name": None,
    "options": [STRING, {"kind": "list", "items": STRING}],
}
SECRET = {
    "kind": "union",
    "name": "ProxyConfigSecret",
    "options": [{"kind": "map", "values": STRING}, STRING],
}


def _list(items: dict[str, Any]) -> dict[str, Any]:
    return {"kind": "list", "items": items}


def _map(values: dict[str, Any]) -> dict[str, Any]:
    return {"kind": "map", "values": values}


def _named(kind: str, name: str) -> dict[str, Any]:
    return {"kind": kind, "name": name}


class TypeTest(unittest.TestCase):
    """The type and the row of each kind."""

    def test_each_kind(self) -> None:
        cases = {
            "string": (STRING, "binary()", "string"),
            "uuid": ({"kind": "uuid"}, "binary()", "string"),
            "date-time": ({"kind": "date-time"}, "binary()", "date_time"),
            "integer": ({"kind": "integer"}, "integer()", "integer"),
            "number": ({"kind": "number"}, "number()", "number"),
            "boolean": ({"kind": "boolean"}, "boolean()", "boolean"),
            "any": (ANY, "json()", "any"),
            "enum": (_named("enum", "UserStatus"), "user_status()", "string"),
            "model": (_named("model", "UserRole"), "user_role()", "{model, user_role}"),
            "list": (_list(STRING), "[binary()]", "{list, string}"),
            "list of lists": (_list(_list(ANY)), "[[json()]]", "{list, {list, any}}"),
            "list of models": (
                _list(_named("model", "UserRole")),
                "[user_role()]",
                "{list, {model, user_role}}",
            ),
            "one text or several": (TEXT_OR_LIST, "[binary()]", "texts"),
            "secret of a proxy config": (
                SECRET,
                "permitio_proxy_configs:secret()",
                "secret_texts",
            ),
        }
        for title, (kind, erlang, row) in cases.items():
            for direction in ("request", "reply", "both"):
                with self.subTest(title, direction=direction):
                    files = emit(model("A", direction, field("x", kind, required=True)))
                    self.assertEqual(types(files, "a"), [f"x := {erlang}"])
                    self.assertEqual(rows(files, "a"), [f'{{x, <<"x">>, {row}, [required]}}'])

    def test_the_names_of_a_map_are_texts_in_a_reply_and_can_be_atoms_in_a_request(self) -> None:
        cases = {
            "texts": (_map(STRING), "#{NAME => binary()}", "{map, string}"),
            "lists": (_map(_list(STRING)), "#{NAME => [binary()]}", "{map, {list, string}}"),
            "maps": (_map(_map(STRING)), "#{NAME => #{NAME => binary()}}", "{map, {map, string}}"),
        }
        names = {"request": "atom() | binary()", "both": "atom() | binary()", "reply": "binary()"}
        for title, (kind, erlang, row) in cases.items():
            for direction, name in names.items():
                with self.subTest(title, direction=direction):
                    files = emit(model("A", direction, field("x", kind, required=True)))
                    self.assertEqual(types(files, "a"), [f"x := {erlang.replace('NAME', name)}"])
                    self.assertEqual(rows(files, "a"), [f'{{x, <<"x">>, {row}, [required]}}'])

    def test_a_map_with_any_values(self) -> None:
        for direction, erlang in {
            "request": "json_object()",
            "both": "json_object()",
            "reply": "#{binary() => json()}",
        }.items():
            with self.subTest(direction):
                files = emit(model("A", direction, field("x", _map(ANY), required=True)))
                self.assertEqual(types(files, "a"), [f"x := {erlang}"])
                self.assertEqual(rows(files, "a"), ['{x, <<"x">>, {map, any}, [required]}'])


class RequestFieldTest(unittest.TestCase):
    """What a caller can write, and has to."""

    def _check(self, erlang: str, flags: str, **more: Any) -> None:
        for direction in ("request", "both"):
            with self.subTest(erlang, direction=direction):
                files = emit(model("A", direction, field("x", **more)))
                self.assertEqual(types(files, "a"), [erlang])
                self.assertEqual(rows(files, "a"), [f'{{x, <<"x">>, string, [{flags}]}}'])

    def test_required(self) -> None:
        self._check("x := binary()", "required", required=True)

    def test_required_and_null_clears(self) -> None:
        self._check(
            "x := binary() | null",
            "required, nullable, clears",
            required=True,
            nullable=True,
            clears=True,
        )

    def test_required_and_null_clears_nothing(self) -> None:
        self._check("x => binary() | null", "required, nullable", required=True, nullable=True)

    def test_optional(self) -> None:
        self._check("x => binary()", "")

    def test_optional_and_null_does_nothing(self) -> None:
        self._check("x => binary()", "nullable", nullable=True)

    def test_optional_and_null_clears(self) -> None:
        self._check("x => binary() | null", "nullable, clears", nullable=True, clears=True)

    def test_a_default_is_for_the_docs_only(self) -> None:
        self._check("x => binary()", "", default="a")

    def test_secret(self) -> None:
        self._check("x => binary() | permitio:hidden(binary())", "secret", secret=True)

    def test_redacted_and_null_clears(self) -> None:
        self._check(
            "x => binary() | permitio:hidden(binary()) | null",
            "nullable, clears, redacted",
            nullable=True,
            clears=True,
            redacted=True,
        )

    def test_a_blank_text_is_refused(self) -> None:
        self._check("x => binary()", "nullable, not_blank", nullable=True, refuses=["blank"])

    def test_an_object_of_an_invite_is_sent_as_null_only_if_it_is_left_out(self) -> None:
        name = "resource_instance_id"
        more: dict[str, Any] = {"required": True, "nullable": True, "refuses": ["blank"]}
        text = "Leave it out for a role in the tenant."
        files = emit(model("UserInviteCreate", "request", field(name, doc=text, **more)))
        self.assertEqual(types(files, "user_invite_create"), [f"{name} => binary()"])
        self.assertEqual(
            rows(files, "user_invite_create"),
            [f'{{{name}, <<"{name}">>, string, [{{always, null}}, not_blank]}}'],
        )
        self.assertEqual(doc(files, "user_invite_create"), f"- `{name}`: {text}")

    def test_a_field_that_the_api_needs_is_sent_with_its_default(self) -> None:
        settings = field("no_direct_roles_on_object", {"kind": "boolean"}, default=False)
        files = emit(model("RoleDerivationSettings", "both", settings))
        name = "no_direct_roles_on_object"
        self.assertEqual(types(files, "role_derivation_settings"), [f"{name} => boolean()"])
        self.assertEqual(
            rows(files, "role_derivation_settings"),
            [f'{{{name}, <<"{name}">>, boolean, [{{always, false}}]}}'],
        )


class ReplyFieldTest(unittest.TestCase):
    """What a caller can read. The map of a reply has every field."""

    def _check(
        self, erlang: str, flags: str, kind: dict[str, Any] | None = None, **more: Any
    ) -> None:
        files = emit(model("A", "reply", field("x", kind, **more)))
        self.assertEqual(types(files, "a"), [erlang])
        self.assertRegex(rows(files, "a")[0], r", \[(.*)\]}$")
        self.assertTrue(rows(files, "a")[0].endswith(f", [{flags}]}}"), rows(files, "a"))

    def test_required(self) -> None:
        self._check("x := binary()", "required", required=True)

    def test_required_and_can_be_null(self) -> None:
        self._check("x := binary() | null", "required, nullable", required=True, nullable=True)

    def test_optional_without_a_default(self) -> None:
        self._check("x := binary() | null", "")
        self._check("x := binary() | null", "nullable", nullable=True)

    def test_secret(self) -> None:
        self._check(
            "x := permitio:hidden(binary())", "required, secret", required=True, secret=True
        )

    def test_redacted_and_optional(self) -> None:
        self._check(
            "x := permitio:hidden(binary()) | null",
            "nullable, redacted",
            nullable=True,
            redacted=True,
        )

    def test_each_default(self) -> None:
        cases: dict[str, tuple[dict[str, Any], Any, str, str]] = {
            "false": ({"kind": "boolean"}, False, "boolean()", "false"),
            "true": ({"kind": "boolean"}, True, "boolean()", "true"),
            "integer": ({"kind": "integer"}, 0, "integer()", "0"),
            "text": (STRING, "access_request", "binary()", '<<"access_request">>'),
            "empty text": (STRING, "", "binary()", '<<"">>'),
            "empty list": (_list(STRING), [], "[binary()]", "[]"),
            "empty object": (_map(STRING), {}, "#{binary() => binary()}", "#{}"),
        }
        for title, (kind, default, erlang, term) in cases.items():
            with self.subTest(title):
                self._check(f"x := {erlang}", f"{{default, {term}}}", kind, default=default)

    def test_the_default_of_a_required_field_is_never_used(self) -> None:
        self._check("x := binary()", "required", required=True, default="a")


class NameTest(unittest.TestCase):
    """The names of models, fields and files."""

    def test_an_sdk_name_is_the_key_and_the_name_of_the_api_stays_in_the_table(self) -> None:
        files = emit(model("A", "reply", field("extends", sdk_name="extended_roles")))
        self.assertEqual(types(files, "a"), ["extended_roles := binary() | null"])
        self.assertEqual(rows(files, "a"), ['{extended_roles, <<"extends">>, string, []}'])

    def test_models_are_in_snake_case_and_exported(self) -> None:
        files = emit(model("ApiKeyRead", "reply", field("id")), enum("UserStatus", "active"))
        self.assertIn("-type api_key_read() :: #{", files[TYPES])
        self.assertIn("-type user_status() :: binary().", files[TYPES])
        exported = files[TYPES].partition("-export_type([")[2].partition("])")[0]
        self.assertEqual(
            " ".join(exported.split()),
            "json/0, json_object/0, api_key_read/0, user_status/0",
        )

    def test_leaves_out_the_pdp_and_what_only_the_sdk_sees(self) -> None:
        files = emit(
            model("A", "reply", field("x")),
            model("B", "reply", field("x"), internal=True),
            model("C", "reply", field("x"), spec="pdp-container"),
            enum("D", "x", spec="pdp-cloud"),
        )
        for name in "bcd":
            self.assertNotIn(f"-type {name}()", files[TYPES])
            self.assertNotIn(f"model({name})", files[TABLES])

    def test_every_file_is_in_the_generated_folder_and_says_how_it_was_made(self) -> None:
        for name, text in emit(model("A", "reply", field("x"))).items():
            with self.subTest(name):
                self.assertTrue(name.startswith(tuple(f"{d}/" for d in emitter.DIRECTORIES)))
                self.assertTrue(
                    text.startswith(
                        "%% Written by `python3 api-specs/kit.py models`. Do not edit.\n"
                        "%%% % @noformat\n"
                    )
                )
                self.assertTrue(text.endswith(".\n"))

    def test_each_table_says_its_direction(self) -> None:
        files = emit(*(model(d.title(), d, field("x")) for d in ("request", "reply", "both")))
        for direction in ("request", "reply", "both"):
            self.assertIn(f"model({direction}) -> {{{direction}, [", files[TABLES])

    def test_no_line_is_too_long(self) -> None:
        long = "delete_target_only_condition_sets"
        files = emit(
            model(
                "A",
                "request",
                field(long, SECRET, required=True, nullable=True, clears=True, secret=True),
                field(f"{long}_too", _map(_map(STRING)), redacted=True, doc=" ".join([long] * 9)),
            )
        )
        lines = [line for text in files.values() for line in text.splitlines()]
        self.assertEqual([line for line in lines if len(line) > 100], [])


class UnknownTest(unittest.TestCase):
    """The emitter stops at what it does not know."""

    def _refuses(self, reason: str, *models: dict[str, Any]) -> None:
        with self.assertRaisesRegex(ValueError, reason):
            emit(*models)

    def test_another_format(self) -> None:
        with self.assertRaisesRegex(ValueError, "format 2"):
            emitter.emit({"format": 2, "models": [], "operations": []})

    def test_another_kind_of_model(self) -> None:
        self._refuses("record", model("A", "reply", field("x"), kind="record"))

    def test_another_direction(self) -> None:
        self._refuses("sideways", model("A", "sideways", field("x")))

    def test_another_type(self) -> None:
        for kind in (
            {"kind": "decimal"},
            {"kind": "page", "items": STRING},
            _list({"kind": "decimal"}),
            {"kind": "union", "name": None, "options": [STRING, ANY]},
        ):
            with self.subTest(kind=kind):
                self._refuses("does not know the type", model("A", "reply", field("x", kind)))

    def test_a_default_without_a_form_in_erlang(self) -> None:
        for default in (1.5, [1], {"a": 1}, 'a"b', "a\\b", "é"):
            with self.subTest(default=default):
                self._refuses(
                    "does not know the default", model("A", "reply", field("x", default=default))
                )

    def test_a_name_that_is_no_plain_atom(self) -> None:
        for name in ("case", "maybe", "Name", "a-b", "1a", ""):
            with self.subTest(name):
                self._refuses("is not a plain atom", model("A", "reply", field(name)))
        self._refuses("is not a plain atom", model("If", "reply", field("x")))
        self._refuses("is not a plain atom", enum("End", "x"))

    def test_a_value_that_the_codec_cannot_refuse(self) -> None:
        integer = {"kind": "integer"}
        for more in ({"refuses": ["colon"]}, {"refuses": ["blank"], "kind": integer}):
            with self.subTest(more):
                self._refuses("A.x", model("A", "request", field("x", **more)))
        self._refuses("A.x", model("A", "reply", field("x", refuses=["blank"])))


class DocTest(unittest.TestCase):
    """The texts for ExDoc."""

    def _field_doc(self, direction: str, **more: Any) -> str:
        return doc(emit(model("A", direction, field("x", **more))), "a")

    def test_a_model_lists_its_fields(self) -> None:
        files = emit(
            model("A", "reply", field("x", doc="The key"), field("y"), doc="An item.\n\nIt is new.")
        )
        self.assertEqual(doc(files, "a"), "An item.\n\nIt is new.\n\n- `x`: The key.\n- `y`")

    def test_long_texts_are_wrapped(self) -> None:
        text = self._field_doc("reply", doc="word " * 30 + "\n\n" + "more " * 30)
        lines = text.splitlines()
        self.assertTrue(lines[0].startswith("- `x`: word"))
        self.assertEqual(lines[2], "")
        self.assertTrue(all(line.startswith("  ") for line in lines[1:] if line))

    def test_early_access(self) -> None:
        files = emit(model("A", "reply", field("x"), stage="early-access"))
        self.assertIn("Early access: it can change, also in a minor release.", doc(files, "a"))

    def test_a_model_for_both_directions_says_that_a_reply_can_have_fewer_fields(self) -> None:
        note = "In a reply too, a field with `=>` is not in the map if it has no value."
        cases: dict[str, tuple[str, dict[str, Any], bool]] = {
            "optional": ("both", {}, True),
            "always there": ("both", {"required": True}, False),
            "only sent": ("request", {}, False),
            "only read": ("reply", {}, False),
        }
        for title, (direction, more, is_said) in cases.items():
            with self.subTest(title):
                files = emit(model("A", direction, field("x", **more), doc="A rule."))
                self.assertEqual(note in doc(files, "a"), is_said)
        both = emit(model("A", "both", field("x"), stage="early-access", doc="A rule."))
        self.assertEqual(
            doc(both, "a"),
            f"A rule.\n\n{note}\n\nEarly access: it can change, also in a minor release.\n\n- `x`",
        )

    def test_an_enum_lists_its_values_with_their_texts(self) -> None:
        texts = {"y": "", "x": "The <first> of [[A]]"}
        files = emit(enum("A", "y", "x", doc="A kind.", value_docs=texts))
        self.assertEqual(
            doc(files, "a"),
            "A kind.\n\n"
            "- `y`\n"
            "- `x`: The &lt;first&gt; of `t:permitio_models:a/0`.\n\n"
            "A reply can have a value that is newer than this list.",
        )

    def test_a_long_text_of_a_value_is_wrapped(self) -> None:
        files = emit(enum("A", "x", value_docs={"x": "word " * 30}))
        first, second, *_ = doc(files, "a").splitlines()
        self.assertTrue(first.startswith("- `x`: word"))
        self.assertTrue(second.startswith("  word"))

    def test_a_request_says_what_happens_without_a_field(self) -> None:
        cases: dict[str, dict[str, Any]] = {
            "- `x`: `null` clears it.": {"nullable": True, "clears": True},
            "- `x`: The API uses `{}` if it is left out.": {"default": {}},
            "- `x`: The SDK sends `null` if it is left out.": {"required": True, "nullable": True},
            "- `x`": {"required": True},
        }
        for text, more in cases.items():
            with self.subTest(text):
                self.assertEqual(self._field_doc("request", **more), text)

    def test_a_change_can_keep_the_old_value_in_place_of_the_default(self) -> None:
        outer = model("Outer", "request", field("parts", _list(_named("model", "Part"))))
        part = model("Part", "request", field("x", default="a"))
        for http_method, text in {
            "POST": '- `x`: The API uses `"a"` if it is left out.',
            "PATCH": "- `x`",
            "PUT": "- `x`",
        }.items():
            for kind in (_named("model", "Part"), _list(_named("model", "Outer"))):
                with self.subTest(http_method, kind=kind):
                    operations = [body("POST", kind), body(http_method, kind)]
                    self.assertEqual(doc(emit(outer, part, operations=operations), "part"), text)

    def test_says_what_is_sent_for_the_field_that_the_api_needs(self) -> None:
        name = "no_direct_roles_on_object"
        files = emit(model("RoleDerivationSettings", "both", field(name, default=False)))
        # A reply has its default too, so there is no note that the field can be missing.
        self.assertEqual(
            doc(files, "role_derivation_settings"),
            f"- `{name}`: The SDK sends `false` if it is left out.",
        )

    def test_markdown_in_a_text_is_escaped_and_code_is_not(self) -> None:
        text = self._field_doc("reply", doc="*a* <b_c> & [d] \\ _e_ and `*f* <g> \\ [h]`.")
        self.assertEqual(
            text, r"- `x`: \*a\* &lt;b_c&gt; &amp; \[d\] \\ \_e\_ and `*f* <g> \ [h]`."
        )

    def test_a_line_never_starts_a_list(self) -> None:
        for mark in ("-", "+", "#", "7.", "7)"):
            with self.subTest(mark):
                text = self._field_doc("reply", doc=("w" * 90) + f" {mark} rest.")
                self.assertEqual(text.splitlines()[1], f"  {mark[:-1]}\\{mark[-1]} rest.")


class LinkTest(unittest.TestCase):
    """The links to functions and types."""

    def _link(self, target: str, *operations: dict[str, Any]) -> str:
        files = emit(
            model("A", "reply", field("x"), doc=f"See [[{target}]]."),
            model("RoleRead", "reply", field("extends", sdk_name="extended_roles")),
            operations=list(operations),
        )
        return doc(files, "a").splitlines()[0]

    def test_a_method_has_the_client_and_its_required_arguments(self) -> None:
        self.assertEqual(
            self._link("userInvites.bulkCreate", operation("userInvites", "bulkCreate", 1)),
            "See `permitio_user_invites:bulk_create/2`.",
        )

    def test_an_iterator_has_the_arguments_of_its_list(self) -> None:
        listed = operation("tenants", "listTenantUsers", 1, iterator="allTenantUsers")
        self.assertEqual(
            self._link("tenants.allTenantUsers", listed),
            "See `permitio_tenants:all_tenant_users/2`.",
        )

    def test_a_filter_is_in_the_function_that_takes_options(self) -> None:
        filters = [{"source": "filter"}]
        listed = operation("roles", "list", iterator="all", query=filters)
        for target, link in {
            "roles.list": "`permitio_roles:list/2`",
            "roles.all": "`permitio_roles:all/2`",
        }.items():
            with self.subTest(target):
                self.assertEqual(self._link(target, listed), f"See {link}.")

    def test_methods_with_other_arguments(self) -> None:
        listed = operation("accessRequests", "list", 3, iterator="all")
        for target, link in {
            "accessRequests.list": "`permitio_access_requests:list/3`",
            "accessRequests.all": "`permitio_access_requests:all/3`",
            "users.getAssignedRoles": "`permitio_users:get_assigned_roles/2`",
        }.items():
            with self.subTest(target):
                self.assertEqual(self._link(target, listed), f"See {link}.")

    def test_the_client_and_authzen_have_modules_of_their_own(self) -> None:
        operations = [operation("permit", "check", 3), operation("authZen", "evaluation", 1)]
        self.assertEqual(self._link("permit.check", *operations), "See `permitio:check/4`.")
        self.assertEqual(
            self._link("authZen.evaluation", *operations), "See `permitio_authzen:evaluation/2`."
        )

    def test_a_model_and_a_field(self) -> None:
        self.assertEqual(self._link("RoleRead"), "See `t:permitio_models:role_read/0`.")
        self.assertEqual(
            self._link("RoleRead.extends"),
            "See `extended_roles` of `t:permitio_models:role_read/0`.",
        )

    def test_a_link_that_leads_nowhere(self) -> None:
        with self.assertRaises(KeyError):
            self._link("users.nothing")


if __name__ == "__main__":
    unittest.main()
