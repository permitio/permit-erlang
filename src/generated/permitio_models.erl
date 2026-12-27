%% Written by `python3 api-specs/kit.py models`. Do not edit.
%%% % @noformat
-module(permitio_models).

-moduledoc """
The maps that the services take and return.

In a request, a field that is not in the map is not sent. In a reply, a field that the API left out
is `null` or its default. A type that both have, such as `t:permitio_models:mapping_rule/0`, can
mark a field with `=>`: without a value, this one is not in the map of a reply either.

A field of the type `t:permitio:hidden/1` holds a credential or personal data: call it to read it,
or open the whole reply with `permitio:reveal/1`.
""".

-export_type([
    json/0, json_object/0, access_request_create_details/0, access_request_details/0,
    access_request_list_item/0, access_request_read/0, access_request_review/0,
    access_request_review_deny/0, access_request_user_create/0, action_block_editable/0,
    action_block_read/0, api_error_code/0, api_key_create/0, api_key_object_type/0,
    api_key_owner_type/0, api_key_read/0, attribute_block_editable/0, attribute_block_read/0,
    attribute_type/0, audit_log_action/0, audit_log_detailed_read/0, audit_log_objects/0,
    audit_log_query_type/0, audit_log_read/0, audit_log_resource/0,
    audit_log_resource_attribute/0, audit_log_tenant/0, audit_log_user/0, auth_mechanism/0,
    bulk_role_assignment_report/0, bulk_role_unassignment_report/0, condition_set_create/0,
    condition_set_read/0, condition_set_render_issue_read/0, condition_set_rule_create/0,
    condition_set_rule_read/0, condition_set_rule_remove/0, condition_set_type/0,
    condition_set_update/0, derived_role_block_edit/0, derived_role_block_read/0,
    derived_role_rule_create/0, derived_role_rule_delete/0, derived_role_rule_read/0,
    elements_config_create/0, elements_config_read/0, elements_config_update/0, elements_login/0,
    elements_type/0, environment_copy/0, environment_copy_conflict_strategy/0,
    environment_copy_scope/0, environment_copy_scope_filters/0, environment_copy_target/0,
    environment_create/0, environment_read/0, environment_statistics/0, environment_update/0,
    environment_with_statistics/0, error_details/0, group_add_role/0, group_assign_user/0,
    group_assignment/0, group_create/0, group_read/0, group_role_read/0, group_role_resource/0,
    group_user_read/0, group_with_members/0, jwks/0, jwks_config/0, mapping_rule/0,
    mapping_rule_http_method/0, mapping_rule_update/0, mapping_rule_url_type/0,
    member_access_level/0, missing_user_policy/0, operation_approval_create_details/0,
    operation_approval_details/0, operation_approval_list_item/0, operation_approval_read/0,
    operation_approval_review/0, operation_approval_user_create/0, pdp_config_read/0,
    pdp_data_refresh_request/0, pdp_data_refresh_response/0, permission_level_role_read/0,
    policy_guard_condition_set/0, policy_guard_rule_create/0, policy_guard_rule_item/0,
    policy_guard_rule_read/0, policy_guard_scope_associate/0, policy_guard_scope_create/0,
    policy_guard_scope_detail/0, policy_guard_scope_detail_create/0, policy_guard_scope_read/0,
    project_create/0, project_read/0, project_update/0, proxy_config_create/0,
    proxy_config_read/0, proxy_config_update/0, relation_block_read/0, relation_create/0,
    relation_read/0, relation_summary/0, relationship_tuple_create/0, relationship_tuple_delete/0,
    relationship_tuple_detailed_read/0, relationship_tuple_read/0, relationship_tuple_summary/0,
    render_issue_code/0, request_status/0, request_type/0, resource_action_create/0,
    resource_action_group_create/0, resource_action_group_read/0, resource_action_group_update/0,
    resource_action_read/0, resource_action_update/0, resource_attribute_create/0,
    resource_attribute_read/0, resource_attribute_update/0, resource_create/0,
    resource_instance_create/0, resource_instance_detailed_read/0, resource_instance_read/0,
    resource_instance_summary/0, resource_instance_update/0, resource_read/0, resource_replace/0,
    resource_role_create/0, resource_role_read/0, resource_role_update/0, resource_update/0,
    role_assignment_create/0, role_assignment_detailed_read/0, role_assignment_read/0,
    role_assignment_remove/0, role_assignment_resource_instance/0, role_assignment_role/0,
    role_assignment_tenant/0, role_assignment_user/0, role_block_editable/0, role_create/0,
    role_create_bulk/0, role_create_bulk_operation_result/0, role_derivation_settings/0,
    role_read/0, role_update/0, search_operator/0, task_result_environment_read/0,
    task_result_policy_guard_scope_read/0, task_status/0, tenant_create/0, tenant_read/0,
    tenant_summary/0, tenant_update/0, user_create/0, user_in_tenant/0, user_invite_approve/0,
    user_invite_create/0, user_invite_read/0, user_invite_status/0, user_invite_update/0,
    user_read/0, user_resource_instance_role/0, user_role/0, user_role_create/0,
    user_role_remove/0, user_status/0, user_update/0, webhook_create_with_elements/0,
    webhook_read/0, webhook_type/0, webhook_update/0
]).

-doc "Any JSON value. In a request, the names in its objects can be atoms.".
-type json() :: null | boolean() | number() | binary() | [json()] | json_object().

-doc "An object with any names, such as the attributes of a user in a request.".
-type json_object() :: #{atom() | binary() => json()}.

-doc """
A part of `t:permitio_models:access_request_user_create/0`.

Early access: it can change, also in a minor release.

- `resource`: resource id or key that the user is requesting access to.
- `resource_instance`: resource instance id or key that the user is requesting access to.
- `role`: role id or key that the user is requesting access to.
- `tenant`: tenant id or key that the user is requesting access to.
""".
-type access_request_create_details() :: #{
    resource => binary(),
    resource_instance => binary(),
    role := binary(),
    tenant := binary()
}.

-doc """
A part of `t:permitio_models:access_request_list_item/0` or
`t:permitio_models:access_request_read/0`.

Early access: it can change, also in a minor release.

- `elements_config_id`: element config id or key that the user is requesting access request from.
- `resource`: resource id or key that the user is requesting access to.
- `resource_instance`: Either the unique id of the resource instance that the user is requesting
  access to, or the URL-friendly key of the &lt;resource_key:resource_instance_key&gt; (i.e:
  file:my_file).
- `role`: role id or key that the user is requesting access to.
- `tenant`: tenant id or key that the user is requesting access to.
""".
-type access_request_details() :: #{
    elements_config_id := binary() | null,
    resource := binary(),
    resource_instance := binary() | null,
    role := binary(),
    tenant := binary()
}.

-doc """
Returned by `permitio_access_requests:list/3` or `permitio_elements:list_access_requests/4`.

Early access: it can change, also in a minor release.

- `details`: details of the access request, including the resource and tenant.
- `created_at`: Date and time when the access request was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the access request belongs to.
- `id`: Unique id of the access request.
- `organization_id`: Unique id of the organization that the access request belongs to.
- `project_id`: Unique id of the project that the access request belongs to.
- `reason`: Optional business justification provided by the user requesting access.
- `requesting_user_email`: email of the user that is requesting the access.
- `requesting_user_first_name`: first name of the user that is requesting the access.
- `requesting_user_id`: optional id of the user that is requesting the access.
- `requesting_user_last_name`: last name of the user that is requesting the access.
- `reviewed_at`: when the access request was reviewed.
- `reviewer_comment`: comment provided by the reviewer_user_id.
- `reviewer_user_id`: Optional id of the user who review the access request.
- `status`: current status of the access request.
- `type`: Always `access_request`: a user asks for a role.
- `updated_at`: Date and time when the access request was last updated/modified (ISO_8601 format).
""".
-type access_request_list_item() :: #{
    details := access_request_details(),
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    reason := binary() | null,
    requesting_user_email := permitio:hidden(binary()) | null,
    requesting_user_first_name := permitio:hidden(binary()) | null,
    requesting_user_id := binary() | null,
    requesting_user_last_name := permitio:hidden(binary()) | null,
    reviewed_at := binary() | null,
    reviewer_comment := binary() | null,
    reviewer_user_id := binary() | null,
    status := request_status(),
    type := request_type(),
    updated_at := binary()
}.

-doc """
Returned by `permitio_access_requests:approve/4`, `permitio_access_requests:cancel/3`,
`permitio_access_requests:create/3` and 9 more.

Early access: it can change, also in a minor release.

- `details`: details of the access request, including the resource and tenant.
- `created_at`: Date and time when the access request was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the access request belongs to.
- `id`: Unique id of the access request.
- `organization_id`: Unique id of the organization that the access request belongs to.
- `project_id`: Unique id of the project that the access request belongs to.
- `reason`: Optional business justification provided by the user requesting access.
- `requesting_user_id`: optional id of the user that is requesting the access.
- `reviewed_at`: when the access request was reviewed.
- `reviewer_comment`: comment provided by the reviewer_user_id.
- `reviewer_user_id`: Optional id of the user who review the access request.
- `status`: current status of the access request.
- `type`: Always `access_request`: a user asks for a role.
- `updated_at`: Date and time when the access request was last updated/modified (ISO_8601 format).
""".
-type access_request_read() :: #{
    details := access_request_details(),
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    reason := binary() | null,
    requesting_user_id := binary() | null,
    reviewed_at := binary() | null,
    reviewer_comment := binary() | null,
    reviewer_user_id := binary() | null,
    status := request_status(),
    type := request_type(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_access_requests:approve/4`, `permitio_access_requests:update_reviewer/4`,
`permitio_elements:approve_access_request/5` and 1 more.

Early access: it can change, also in a minor release.

- `reviewer_comment`: If you leave it out, the API removes the comment of an earlier review.

  comment provided by the reviewer_user_id.
- `role`: Set it only for `permitio_elements:update_access_request_reviewer/5`, which changes the
  role that the request asks for. The methods that approve a request refuse it.

  role id or key that the user is requesting access to.
""".
-type access_request_review() :: #{
    reviewer_comment => binary(),
    role => binary()
}.

-doc """
Sent by `permitio_access_requests:deny/4` or `permitio_elements:deny_access_request/5`.

Early access: it can change, also in a minor release.

- `reviewer_comment`: If you leave it out, the API removes the comment of an earlier review.

  comment provided by the reviewer_user_id.
""".
-type access_request_review_deny() :: #{
    reviewer_comment => binary()
}.

-doc """
Sent by `permitio_access_requests:create/3` or `permitio_elements:create_access_request/4`.

Early access: it can change, also in a minor release.

- `details`: details of the access request, including the resource and tenant.
- `reason`: Optional business justification provided by the user requesting access.
""".
-type access_request_user_create() :: #{
    details := access_request_create_details(),
    reason => binary()
}.

-doc """
A part of `t:permitio_models:resource_create/0`, `t:permitio_models:resource_replace/0` or
`t:permitio_models:resource_update/0`.

- `attributes`: Metadata of your own about the action, by name. If you leave it out, an action
  that the resource already has keeps its metadata. `null` clears it.
- `description`: optional description string explaining what this action represents in your
  system. `null` clears it.
- `name`: a more descriptive name for the action.
""".
-type action_block_editable() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    name => binary()
}.

-doc """
A part of `t:permitio_models:resource_read/0`.

- `attributes`: Metadata of your own about the action, by name. Null if it has none.
- `description`: optional description string explaining what this action represents in your
  system.
- `id`: Unique id of the action.
- `key`: action key.
- `name`: a more descriptive name for the action.
""".
-type action_block_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}) | null,
    description := binary() | null,
    id := binary(),
    key := binary() | null,
    name := binary() | null
}.

-doc """
A part of `t:permitio_models:error_details/0`.

- `INVALID_INPUT`: The request is not valid. The message says why.
- `INVALID_JWKS_CONFIGURATION`: The API could not read a valid key set for the JWKS config of the
  environment.
- `UNEXPECTED_ERROR`: The API could not finish the request for a reason that has no code of its
  own.
- `NOT_FOUND`: There is no such object, or the API key cannot see it.
- `DUPLICATE_ENTITY`: There is already an object with this key, or with another value that has to
  be unique.
- `EMPTY_DECISION_LOGS`
- `MISSING_REQUEST_ATTRIBUTE`
- `FORBIDDEN_ACCESS`: The API key may not do this, or nobody may, for example because the object
  is built in.
- `INVALID_PERMISSION_FORMAT`: A permission is neither an ID nor written as `document:read`.
- `MISSING_PERMISSIONS`: A permission in the request does not exist. Create the resource and its
  action first.
- `UNSUPPORTED_ATTRIBUTE_TYPE`: A condition uses an attribute whose type this kind of condition
  set does not support.
- `MISSING_RESOURCE_ATTRIBUTE`: A condition uses an attribute that the resource does not have.
- `MISMATCH_ATTRIBUTES_TYPES`: Two attributes that a condition compares do not have the same type,
  or a relationship tuple connects objects of different tenants.
- `INVALID_POLICY_REPO_STATUS`: The policy repository cannot be activated in the status that it
  has.
- `INVALID_SMTP_CONFIGURATION`: Permit could not send an email with the settings of your email
  provider.
- `MISMATCH_RESOURCE_INSTANCES_TENANTS`: The request names another tenant than that of the
  resource instance, or names none where a new resource instance needs one.
- `PAGINATION_SIZE_OVERREACHED`: There are more results than the API returns for one query. Use
  filters, or a shorter time.
- `MISMATCH_RELATION_TYPE`: The subject or the object of a relationship tuple does not have the
  resource type that the relation connects.
- `CONCURRENT_OPERATION_DISALLOWED`: The same operation is still running. Wait until it has ended,
  and try again.
- `UNAUTHORIZED`: The request has no valid API key.
- `CONDITION_SET_OVER_DEPTH`: With this change, the conditions of a set would be nested too deeply
  for the PDP. Nothing was changed.
- `POLICY_GUARD_PROTECTED`: A policy guard protects the environment from this change. An admin of
  the organization can take the project out of the scope of the guard.
- `KEY_SCOPE`: The API key has no access to the environment: it is for another project or
  organization, or its access level is too low.
- `NOT_PROVISIONED`: Nexus PDP is not active for the environment. The support of Permit can
  activate it.
- `POLICY_BUILD_NOT_RECORDED`: The environment exists, but no build of its policy is recorded yet.

A reply can have a value that is newer than this list.
""".
-type api_error_code() :: binary().

-doc """
Sent by `permitio_api_keys:create/2`.

- `access_level`: If you leave it out, the key gets `admin` access. The API uses `"admin"` if it
  is left out.
- `environment_id`: The ID of the environment. A key for one environment needs it. Leave it out
  for a key for a project or an organization.
- `name`: A text by which you recognize the key. If you leave it out, the API makes one.
- `object_type`: If you leave it out, the key is for one environment, and needs the ID of the
  project and of the environment. The API uses `"env"` if it is left out.
- `organization_id`: The ID of the organization that the key belongs to. A key for a project or an
  environment needs it too.
- `owner_type`: If you leave it out, it is `member`. The API uses `"member"` if it is left out.
- `project_id`: The ID of the project. A key for a project or an environment needs it. Leave it
  out for a key for the whole organization.
""".
-type api_key_create() :: #{
    access_level => member_access_level(),
    environment_id => binary(),
    name => binary(),
    object_type => api_key_object_type(),
    organization_id := binary(),
    owner_type => api_key_owner_type(),
    project_id => binary()
}.

-doc """
Sent by `permitio_api_keys:list/2`.

- `org`: The whole organization, with all its projects and environments.
- `project`: One project, with all its environments.
- `env`: One environment, and none of the others in its project.

A reply can have a value that is newer than this list.
""".
-type api_key_object_type() :: binary().

-doc """
A part of `t:permitio_models:api_key_create/0` or `t:permitio_models:api_key_read/0`.

- `pdp_config`: A PDP uses the key, which belongs to its configuration.
- `member`: A member of the organization uses the key, or your own code. Only this type can be
  created with `permitio_api_keys:create/2`.
- `elements`: Permit Elements uses the key.
- `nats_pdp_config`: The Nexus PDP of the environment uses the key.

A reply can have a value that is newer than this list.
""".
-type api_key_owner_type() :: binary().

-doc """
Returned by `permitio_api_keys:create/2`, `permitio_api_keys:get/2`,
`permitio_api_keys:get_environment_key/3` and 2 more.

- `access_level`: What the key may do in the organization, the project or the environment that it
  is for.
- `created_at`: Date and time when the key was created.
- `environment`: The environment that the key is for, as an object. Null if the key is not for one
  environment, or if the reply does not have the object.
- `environment_id`: The ID of the environment that the key is for. Null for a key for a project or
  an organization.
- `id`: The ID of the key, which `permitio_api_keys:get/2` and `permitio_api_keys:delete/2` take.
  It is not the secret.
- `last_used_at`: Date and time when the key was last used. Null if no use is recorded.
- `name`: The text by which you recognize the key. It can be null.
- `object_type`: Whether the key is for an organization, a project or an environment.
- `organization_id`: The ID of the organization that the key belongs to.
- `owner_type`: What uses the key, such as a member or a PDP.
- `project`: The project of the key, as an object. Null for a key for the whole organization, or
  if the reply does not have the object.
- `project_id`: The ID of the project that the key is for, or of the project of its environment.
  Null for a key for the whole organization.
- `secret`: The API key itself, which a client or a PDP sends to log in. Null in the results of
  `permitio_api_keys:list/2`.
""".
-type api_key_read() :: #{
    access_level := member_access_level(),
    created_at := binary(),
    environment := environment_read() | null,
    environment_id := binary() | null,
    id := binary(),
    last_used_at := binary() | null,
    name := binary() | null,
    object_type := api_key_object_type(),
    organization_id := binary(),
    owner_type := api_key_owner_type(),
    project := project_read() | null,
    project_id := binary() | null,
    secret := permitio:hidden(binary()) | null
}.

-doc """
A part of `t:permitio_models:resource_create/0`, `t:permitio_models:resource_replace/0` or
`t:permitio_models:resource_update/0`.

- `description`: optional description string explaining what data this attribute will store.
  `null` clears it.
- `type`: The type of the attribute, we currently support: `bool`, `number` (ints, floats), `time`
  (a timestamp), `string`, `array`, `json`, `object`, and `object_array` (a list of objects).
""".
-type attribute_block_editable() :: #{
    description => binary() | null,
    type := attribute_type()
}.

-doc """
A part of `t:permitio_models:resource_read/0`.

- `description`: optional description string explaining what data this attribute will store.
- `id`: Unique id of the attribute.
- `key`: The key of the attribute.
- `type`: The type of the attribute, we currently support: `bool`, `number` (ints, floats), `time`
  (a timestamp), `string`, `array`, `json`, `object`, and `object_array` (a list of objects).
""".
-type attribute_block_read() :: #{
    description := binary() | null,
    id := binary(),
    key := binary() | null,
    type := attribute_type()
}.

-doc """
A part of `t:permitio_models:attribute_block_editable/0`,
`t:permitio_models:attribute_block_read/0`, `t:permitio_models:audit_log_resource_attribute/0` and
3 more.

- `bool`: `true` or `false`.
- `number`: A number, with or without a fraction.
- `string`: A text.
- `time`: A point in time.
- `array`: A list of values.
- `json`: Any JSON value.
- `object`: A JSON object.
- `object_array`: A list of JSON objects.

A reply can have a value that is newer than this list.
""".
-type attribute_type() :: binary().

-doc """
A part of `t:permitio_models:audit_log_objects/0`.

- `created_at`: Date and time when the action was created.
- `id`: The ID of the action.
- `key`: The key of the action, such as `read`.
- `name`: The name of the action, for people to read. It can be null.
- `updated_at`: Date and time when the action was last changed.
""".
-type audit_log_action() :: #{
    created_at := binary(),
    id := binary(),
    key := binary(),
    name := binary() | null,
    updated_at := binary()
}.

-doc """
Returned by `permitio_audit_logs:get/2`.

- `action`: The key of the action, such as `read`. Null if the query does not name one.
- `context`: The context that the query was sent with.
- `decision`: `true` if the PDP allowed the action, `false` if it denied it. Null if the query has
  no such answer, such as one for a list of permissions.
- `environment_id`: The ID of the environment that the PDP decided for.
- `id`: The ID of the audit log, which `permitio_audit_logs:get/2` takes.
- `input`: The query as the PDP got it, such as the user, the action and the resource of a check.
- `objects`: The API no longer fills them, so in a new audit log each of them is null.
- `organization_id`: The ID of the organization that the environment belongs to.
- `pdp_config_id`: The ID of the configuration of the PDP that decided, as in `id` of
  `t:permitio_models:pdp_config_read/0`. Null if it is not known.
- `project_id`: The ID of the project that the environment belongs to.
- `query`: What the PDP asked its policy, such as `permit/root` for a check.
- `raw_data`: The decision log as the engine of the PDP wrote it. Its `engine` names the engine,
  such as `OPA`.
- `resource_type`: The key of the resource type, such as `document`. Null if the query does not
  name one.
- `result`: The whole answer of the PDP. Its form depends on the query.
- `tenant`: The key of the tenant that the PDP decided in. Null if the query does not name one.
- `timestamp`: Date and time when the PDP decided.
- `user_email`: The email of the user, from the query or from what the PDP knows. Null if neither
  has one.
- `user_key`: The key of the user that the query is about. Null if it does not name one.
- `user_name`: The first and last name of the user in one text, from the query or from what the
  PDP knows. Null if neither has one.
""".
-type audit_log_detailed_read() :: #{
    action := binary() | null,
    context := permitio:hidden(json()) | null,
    decision := boolean() | null,
    environment_id := binary(),
    id := binary(),
    input := permitio:hidden(json()) | null,
    objects := audit_log_objects() | null,
    organization_id := binary(),
    pdp_config_id := binary() | null,
    project_id := binary(),
    query := binary() | null,
    raw_data := permitio:hidden(#{binary() => json()}),
    resource_type := binary() | null,
    result := permitio:hidden(json()) | null,
    tenant := binary() | null,
    timestamp := binary(),
    user_email := permitio:hidden(binary()) | null,
    user_key := binary() | null,
    user_name := permitio:hidden(binary()) | null
}.

-doc """
A part of `t:permitio_models:audit_log_detailed_read/0`.

- `action_object`: The action that the PDP decided about. Null in a new audit log.
- `environment_object`: The environment that the PDP decided for. Null in a new audit log.
- `organization_object`: The organization that the environment belongs to. Null in a new audit
  log.
- `pdp_config_object`: The configuration of the PDP that decided. Null in a new audit log.
- `project_object`: The project that the environment belongs to. Null in a new audit log.
- `resource_type_object`: The resource type that the PDP decided about. Null in a new audit log.
- `tenant_object`: The tenant that the PDP decided in. Null in a new audit log.
- `user_object`: The user that the PDP decided about. Null in a new audit log.
""".
-type audit_log_objects() :: #{
    action_object := audit_log_action() | null,
    environment_object := permitio:hidden(#{binary() => json()}) | null,
    organization_object := permitio:hidden(#{binary() => json()}) | null,
    pdp_config_object := permitio:hidden(#{binary() => json()}) | null,
    project_object := permitio:hidden(#{binary() => json()}) | null,
    resource_type_object := audit_log_resource() | null,
    tenant_object := audit_log_tenant() | null,
    user_object := audit_log_user() | null
}.

-doc """
Sent by `permitio_audit_logs:list/2`.

- `check`: Permission checks, one at a time or in bulk. The API lists these if the filter is left
  out.
- `get_user_permissions`: Queries for the permissions of a user, as
  `permitio:get_user_permissions/2` sends them.
- `get_authorized_users`: Queries for the users who may do an action, as
  `permitio:get_authorized_users/3` sends them.
- `none`: Queries of every type.

A reply can have a value that is newer than this list.
""".
-type audit_log_query_type() :: binary().

-doc """
Returned by `permitio_audit_logs:list/2`.

- `action`: The key of the action, such as `read`. Null if the query does not name one.
- `context`: The context that the query was sent with.
- `decision`: `true` if the PDP allowed the action, `false` if it denied it. Null if the query has
  no such answer, such as one for a list of permissions.
- `environment_id`: The ID of the environment that the PDP decided for.
- `id`: The ID of the audit log, which `permitio_audit_logs:get/2` takes.
- `input`: The query as the PDP got it, such as the user, the action and the resource of a check.
- `organization_id`: The ID of the organization that the environment belongs to.
- `pdp_config_id`: The ID of the configuration of the PDP that decided, as in `id` of
  `t:permitio_models:pdp_config_read/0`. Null if it is not known.
- `project_id`: The ID of the project that the environment belongs to.
- `query`: What the PDP asked its policy, such as `permit/root` for a check.
- `resource_type`: The key of the resource type, such as `document`. Null if the query does not
  name one.
- `result`: The whole answer of the PDP. Its form depends on the query.
- `tenant`: The key of the tenant that the PDP decided in. Null if the query does not name one.
- `timestamp`: Date and time when the PDP decided.
- `user_email`: The email of the user, from the query or from what the PDP knows. Null if neither
  has one.
- `user_key`: The key of the user that the query is about. Null if it does not name one.
- `user_name`: The first and last name of the user in one text, from the query or from what the
  PDP knows. Null if neither has one.
""".
-type audit_log_read() :: #{
    action := binary() | null,
    context := permitio:hidden(json()) | null,
    decision := boolean() | null,
    environment_id := binary(),
    id := binary(),
    input := permitio:hidden(json()) | null,
    organization_id := binary(),
    pdp_config_id := binary() | null,
    project_id := binary(),
    query := binary() | null,
    resource_type := binary() | null,
    result := permitio:hidden(json()) | null,
    tenant := binary() | null,
    timestamp := binary(),
    user_email := permitio:hidden(binary()) | null,
    user_key := binary() | null,
    user_name := permitio:hidden(binary()) | null
}.

-doc """
A part of `t:permitio_models:audit_log_objects/0`.

- `attributes`: The attributes that the resource type defines, each with its type. It can be null.
- `created_at`: Date and time when the resource type was created.
- `id`: The ID of the resource type.
- `key`: The key of the resource type, such as `document`.
- `name`: The name of the resource type, for people to read. It can be null.
- `updated_at`: Date and time when the resource type was last changed.
""".
-type audit_log_resource() :: #{
    attributes := [audit_log_resource_attribute()] | null,
    created_at := binary(),
    id := binary(),
    key := binary(),
    name := binary() | null,
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:audit_log_resource/0`.

- `key`: The key of the attribute, such as `department`.
- `type`: Which kind of value the attribute holds.
""".
-type audit_log_resource_attribute() :: #{
    key := binary(),
    type := attribute_type()
}.

-doc """
A part of `t:permitio_models:audit_log_objects/0`.

- `attributes`: The attributes of the tenant, by name. It can be null.
- `created_at`: Date and time when the tenant was created.
- `id`: The ID of the tenant.
- `key`: The key of the tenant.
- `name`: The name of the tenant, for people to read. It can be null.
- `updated_at`: Date and time when the tenant was last changed.
""".
-type audit_log_tenant() :: #{
    attributes := permitio:hidden(#{binary() => json()}) | null,
    created_at := binary(),
    id := binary(),
    key := binary(),
    name := binary() | null,
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:audit_log_objects/0`.

- `assigned_roles`: The keys of the roles that the user has. It can be null.
- `attributes`: The attributes of the user, by name. It can be null.
- `created_at`: Date and time when the user was created.
- `email`: The email of the user. Null if Permit does not have one.
- `first_name`: The first name of the user. Null if Permit does not have one.
- `id`: The ID of the user.
- `key`: The key of the user.
- `last_name`: The last name of the user. Null if Permit does not have one.
- `updated_at`: Date and time when the user was last changed.
""".
-type audit_log_user() :: #{
    assigned_roles := [binary()] | null,
    attributes := permitio:hidden(#{binary() => json()}) | null,
    created_at := binary(),
    email := permitio:hidden(binary()) | null,
    first_name := permitio:hidden(binary()) | null,
    id := binary(),
    key := binary(),
    last_name := permitio:hidden(binary()) | null,
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:proxy_config_create/0`, `t:permitio_models:proxy_config_read/0` or
`t:permitio_models:proxy_config_update/0`.

- `Bearer`: The secret is a token, sent as a bearer token in the `Authorization` header.
- `Basic`: The secret is a user name and a password, sent with HTTP basic authentication.
- `Headers`: The secret is an object of header names and values, which are added to the request.

A reply can have a value that is newer than this list.
""".
-type auth_mechanism() :: binary().

-doc """
Returned by `permitio_role_assignments:bulk_assign/2`.

- `assignments_created`: How many role assignments are new. One that existed already does not
  count, nor does one that an earlier attempt of the same call created.
""".
-type bulk_role_assignment_report() :: #{
    assignments_created := integer()
}.

-doc """
Returned by `permitio_role_assignments:bulk_unassign/2`.

- `assignments_removed`: How many role assignments were removed. One that did not exist does not
  count, nor does one that an earlier attempt of the same call removed.
""".
-type bulk_role_unassignment_report() :: #{
    assignments_removed := integer()
}.

-doc """
Sent by `permitio_condition_sets:create/2`.

- `conditions`: For example `{"allOf": [{"user.age": {"greater-than": 18}}]}`. The API refuses a
  new set that leaves them out. An empty `anyOf` or `allOf` is no condition, and excludes nothing:
  a resource set that has no other condition holds every resource of its type. Check a list that
  can be empty before you build an `anyOf` from it.

  a boolean expression that consists of multiple conditions, with and/or logic. The API uses `{}`
  if it is left out.
- `description`: an optional longer description of the set.
- `key`: A unique id by which Permit will identify the condition set. The key will be used as the
  generated rego rule name.
- `name`: A descriptive name for the set, i.e: 'US based employees' or 'Users behind VPN'.
- `parent_id`: The ID of the parent, not its key. The parent has the same type, and is for the
  same resource.

  Parent Condition Set.
- `resource_id`: The key or ID of the resource. A resource set needs it, and also the type
  `resourceset`.

  For ResourceSets, the id of the base resource.
- `type`: If you leave it out, the set is a user set.

  the type of the set: UserSet or ResourceSet. The API uses `"userset"` if it is left out.
""".
-type condition_set_create() :: #{
    conditions => json_object(),
    description => binary(),
    key := binary(),
    name := binary(),
    parent_id => binary(),
    resource_id => binary(),
    type => condition_set_type()
}.

-doc """
Returned by `permitio_condition_sets:ancestors/2`, `permitio_condition_sets:create/2`,
`permitio_condition_sets:descendants/2` and 3 more.

- `conditions`: a boolean expression that consists of multiple conditions, with and/or logic.
- `created_at`: Date and time when the condition set was created (ISO_8601 format).
- `description`: an optional longer description of the set.
- `environment_id`: Unique id of the environment that the condition set belongs to.
- `id`: Unique id of the condition set.
- `key`: A unique id by which Permit will identify the condition set. The key will be used as the
  generated rego rule name.
- `name`: A descriptive name for the set, i.e: 'US based employees' or 'Users behind VPN'.
- `organization_id`: Unique id of the organization that the condition set belongs to.
- `parent_id`: Parent Condition Set.
- `project_id`: Unique id of the project that the condition set belongs to.
- `render_issue`: Set when the policy of this version of the condition set cannot be generated.
  Until it is fixed, PDPs keep the policy they last received for the set, if any; a set that was
  never applied has none. Null when there is no known issue.
- `resource`: The resource of a resource set, as an object. Null for a user set, or if the reply
  does not have the object.
- `resource_id`: For ResourceSets, the id of the base resource.
- `type`: the type of the set: UserSet or ResourceSet.
- `updated_at`: Date and time when the condition set was last updated/modified (ISO_8601 format).
""".
-type condition_set_read() :: #{
    conditions := #{binary() => json()},
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    parent_id := binary() | null,
    project_id := binary(),
    render_issue := condition_set_render_issue_read() | null,
    resource := resource_read() | null,
    resource_id := binary() | null,
    type := condition_set_type(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:condition_set_read/0`.

- `code`: What is wrong: `opa_check`, OPA refuses the policy generated from the set; `unreadable`,
  the stored conditions of the set, or of one of its parent sets, cannot be read; `portability`,
  its conditions cannot be written as a policy that every PDP can load; `too_large`, the set with
  the conditions of its parent sets is too large to generate.
- `message`: What is wrong, in plain text, at most 1000 characters.
- `since`: When the issue was first found. A fixed version of the set that is applied ends it.
""".
-type condition_set_render_issue_read() :: #{
    code := render_issue_code(),
    message := binary(),
    since := binary()
}.

-doc """
Sent by `permitio_condition_set_rules:create/2`.

- `is_resource`: if True, will set the condition set rule to the resource's autogen resource-set.
  The API uses `false` if it is left out.
- `is_role`: if True, will set the condition set rule to the role's autogen user-set. The API uses
  `false` if it is left out.
- `permission`: The permission that will be granted to the userset \*on\* the resourceset. The
  permission can be either a resource action id, or `{resource_key}:{action_key}`, i.e: the
  "permission name".
- `resource_set`: The resourceset that represents the resources that are granted for access, i.e:
  all the resources matching this rule can be accessed by the userset to perform the granted
  \*permission\*.
- `user_set`: The userset that will be given permission, i.e: all the users matching this rule
  will be given the specified permission.
""".
-type condition_set_rule_create() :: #{
    is_resource => boolean(),
    is_role => boolean(),
    permission := binary(),
    resource_set := binary(),
    user_set := binary()
}.

-doc """
Returned by `permitio_condition_set_rules:create/2` or `permitio_condition_set_rules:list/2`.

- `created_at`: Date and time when the condition set rule was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the condition set rule belongs to.
- `id`: Unique id of the condition set rule.
- `key`: A unique id by which Permit will identify this condition set rule.
- `organization_id`: Unique id of the organization that the condition set rule belongs to.
- `permission`: a permission that is currently granted to the userset \*on\* the resourceset.
- `project_id`: Unique id of the project that the condition set rule belongs to.
- `resource_set`: the resourceset that represents the resources that are currently granted for
  access, i.e: all the resources matching this rule can be accessed by the userset to perform the
  granted \*permission\*.
- `updated_at`: Date and time when the condition set rule was last updated/modified (ISO_8601
  format).
- `user_set`: the userset that is currently granted permissions, i.e: all the users matching this
  rule are granted the permission on the resourceset.
""".
-type condition_set_rule_read() :: #{
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    key := binary(),
    organization_id := binary(),
    permission := binary(),
    project_id := binary(),
    resource_set := binary(),
    updated_at := binary(),
    user_set := binary()
}.

-doc """
Sent by `permitio_condition_set_rules:delete/2`.

- `is_resource`: if True, will set the condition set rule to the resource's autogen resource-set.
  The API uses `false` if it is left out.
- `is_role`: if True, will set the condition set rule to the role's autogen user-set. The API uses
  `false` if it is left out.
- `permission`: The permission that will be removed from the userset \*on\* the resourceset. The
  permission can be either a resource action id, or `{resource_key}:{action_key}`, i.e: the
  "permission name".
- `resource_set`: The resourceset that represents the resources that are no longer granted for
  access, i.e: all the resources matching this rule can no longer be accessed by the userset, and
  will be revoked the specified \*permission\*.
- `user_set`: The userset that will be unassigned these permission, i.e: all the users matching
  this rule will lose the specified permission.
""".
-type condition_set_rule_remove() :: #{
    is_resource => boolean(),
    is_role => boolean(),
    permission := binary(),
    resource_set := binary(),
    user_set := binary()
}.

-doc """
Sent by `permitio_condition_sets:list/2`.

- `userset`: The users whose attributes match the conditions.
- `resourceset`: The objects of one resource type whose attributes match the conditions.

A reply can have a value that is newer than this list.
""".
-type condition_set_type() :: binary().

-doc """
Sent by `permitio_condition_sets:update/3`.

- `conditions`: Emptying them does not take access away, see `permitio_condition_sets:update/3`.
  An empty `anyOf` or `allOf` is no condition, and excludes nothing: a resource set that has no
  other condition holds every resource of its type. Check a list that can be empty before you
  build an `anyOf` from it.

  a boolean expression that consists of multiple conditions, with and/or logic.
- `description`: an optional longer description of the set. `null` clears it.
- `name`: A descriptive name for the set, i.e: 'US based employees' or 'Users behind VPN'.
- `parent_id`: Parent Condition Set. `null` clears it.
""".
-type condition_set_update() :: #{
    conditions => json_object(),
    description => binary() | null,
    name => binary(),
    parent_id => binary() | null
}.

-doc """
A part of `t:permitio_models:resource_role_create/0`, `t:permitio_models:resource_role_update/0`,
`t:permitio_models:role_block_editable/0` and 3 more. For a role that exists, the API keeps the
part that this leaves out. `users_with_role` of `t:permitio_models:derived_role_block_edit/0`
replaces the list of rules. To change the settings of a rule that the role already has, remove the
rule with one call, and add it with the new settings in the next. The `settings` of
`t:permitio_models:derived_role_block_edit/0` of this block counts for all rules of the role.

- `users_with_role`: the rules of the derived role.
- `settings`: the settings of the derived role.
""".
-type derived_role_block_edit() :: #{
    users_with_role => [derived_role_rule_create()],
    settings => role_derivation_settings()
}.

-doc """
A part of `t:permitio_models:resource_role_read/0` or `t:permitio_models:role_read/0`.

- `id`: The unique id of the derived_role.
- `users_with_role`: the rules of the derived role.
- `settings`: the settings of the derived role.
""".
-type derived_role_block_read() :: #{
    id := binary(),
    users_with_role := [derived_role_rule_read()],
    settings := role_derivation_settings() | null
}.

-doc """
Sent by `permitio_resource_roles:create_role_derivation/4`.

- `linked_by_relation`: the relation key that needs to exist between the resource and the related
  resource.
- `on_resource`: the resource key that needs to exist on the related role (from the relation).
- `role`: the role key that needs to exist on the related resource (from the relation).
- `settings`: `permitio_resource_roles:create_role_derivation/4` does not keep these settings.
  Give them with the rule in `granted_to` of `t:permitio_models:resource_role_create/0` or
  `granted_to` of `t:permitio_models:resource_role_update/0`, as
  `t:permitio_models:derived_role_block_edit/0` says.

  the settings of the derived role rule.
""".
-type derived_role_rule_create() :: #{
    linked_by_relation := binary(),
    on_resource := binary(),
    role := binary(),
    settings => role_derivation_settings()
}.

-doc """
Sent by `permitio_resource_roles:delete_role_derivation/4`.

- `linked_by_relation`: the relation key that needs to exist between the resource and the related
  resource.
- `on_resource`: the resource key that needs to exist on the related role (from the relation).
- `role`: the role key that needs to exist on the related resource (from the relation).
- `settings`: the settings of the derived role rule.
""".
-type derived_role_rule_delete() :: #{
    linked_by_relation := binary(),
    on_resource := binary(),
    role := binary(),
    settings => role_derivation_settings()
}.

-doc """
Returned by `permitio_resource_roles:create_role_derivation/4`.

- `linked_by_relation`: the relation key that needs to exist between the resource and the related
  resource.
- `on_resource`: the resource key that needs to exist on the related role (from the relation).
- `relation_id`: the relation id that needs to exist between the resource and the related
  resource.
- `resource_id`: the resource id that needs to exist on the related role (from the relation).
- `role`: the role key that needs to exist on the related resource (from the relation).
- `role_id`: the role id that needs to exist on the related resource (from the relation).
- `settings`: the settings of the derived role rule.
""".
-type derived_role_rule_read() :: #{
    linked_by_relation := binary(),
    on_resource := binary(),
    relation_id := binary(),
    resource_id := binary(),
    role := binary(),
    role_id := binary(),
    settings := role_derivation_settings() | null
}.

-doc """
Sent by `permitio_elements_configs:create/2`.

Early access: it can change, also in a minor release.

- `elements_type`: The type of the elements interface, e.g: user management.
- `email_notifications`: Whether to send email notifications to users using your Email Provider
  you set. The API uses `false` if it is left out.
- `key`: A URL-friendly name of the elements_config (i.e: slug). You will be able to query later
  using this key instead of the id (UUID) of the elements_config.
- `name`: The name of the elements_config.
- `roles_to_levels`: The keys are the levels `LEVEL_1`, `LEVEL_2`, `LEVEL_3`, `LEVEL_4`, `HIDDEN`
  and `UNCONFIGURED`. The values are the keys or IDs of the roles that have the level.

  Obj with levels as keys and role ids as values.
- `settings`: Obj with the options of the elements interface, e.g: primary color.
- `webhook`: What Permit calls with the events of the component. If you leave it out, Permit calls
  nothing.
""".
-type elements_config_create() :: #{
    elements_type := elements_type(),
    email_notifications => boolean(),
    key := binary(),
    name := binary(),
    roles_to_levels := #{atom() | binary() => [binary()]},
    settings := json_object() | permitio:hidden(json_object()),
    webhook => webhook_create_with_elements()
}.

-doc """
Returned by `permitio_elements_configs:create/2`, `permitio_elements_configs:get/2`,
`permitio_elements_configs:list/1` and 1 more.

Early access: it can change, also in a minor release.

- `created_at`: Date and time when the elements_config was created (ISO_8601 format).
- `elements_type`: The type of the elements interface, e.g: user management.
- `email_notifications`: Whether to send email notifications to users using your Email Provider
  you set.
- `environment_id`: Unique id of the environment that the elements_config belongs to.
- `id`: Unique id of the elements_config.
- `is_active`: `false` until a user loads the component for the first time.
- `key`: A URL-friendly name of the elements_config (i.e: slug). You will be able to query later
  using this key instead of the id (UUID) of the elements_config.
- `name`: The name of the elements_config.
- `organization_id`: Unique id of the organization that the elements_config belongs to.
- `project_id`: Unique id of the project that the elements_config belongs to.
- `roles_to_levels`: Obj with levels as keys and role ids as values.
- `settings`: Obj with the options of the elements interface, e.g: primary color.
- `updated_at`: Date and time when the elements_config was last updated/modified (ISO_8601
  format).
- `webhook`: What Permit calls with the events of the component. Null if there is no webhook. It
  never has the bearer token.
""".
-type elements_config_read() :: #{
    created_at := binary(),
    elements_type := elements_type(),
    email_notifications := boolean(),
    environment_id := binary(),
    id := binary(),
    is_active := boolean(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    project_id := binary(),
    roles_to_levels := #{binary() => [permission_level_role_read()]},
    settings := permitio:hidden(#{binary() => json()}),
    updated_at := binary(),
    webhook := webhook_read() | null
}.

-doc """
Sent by `permitio_elements_configs:update/3`.

Early access: it can change, also in a minor release.

- `elements_type`: The type of the elements interface, e.g: user management.
- `email_notifications`: Whether to send email notifications to users using your Email Provider
  you set.
- `name`: The name of the elements_config.
- `roles_to_levels`: The keys are the levels `LEVEL_1`, `LEVEL_2`, `LEVEL_3`, `LEVEL_4`, `HIDDEN`
  and `UNCONFIGURED`. The values are the keys or IDs of the roles that have the level. A role that
  is left out keeps its level. To take it away, list the role under `HIDDEN`.

  Obj with levels as keys and role ids as values.
- `settings`: Obj with the options of the elements interface, e.g: primary color.
- `webhook`: Replaces the URL and the bearer token of the webhook together. If you leave it out,
  the webhook stays as it is.
""".
-type elements_config_update() :: #{
    elements_type => elements_type(),
    email_notifications => boolean(),
    name => binary(),
    roles_to_levels := #{atom() | binary() => [binary()]},
    settings => json_object() | permitio:hidden(json_object()),
    webhook => webhook_update()
}.

-doc """
Returned by `permitio_elements:login_as/3`.

- `elements_token`: Pass it as `elements_token` to the other methods of `elements`, which then act
  as this user.
- `error`: Why the API refused the login, in words. Null if the login worked.
- `error_code`: Why the API refused the login, as an HTTP status: 404 if there is no such user or
  tenant, or the user is not in the tenant, and 403 if the API key may not log users in. Null if
  the login worked.
- `extra`: More about the error, such as which user or tenant was not found. Null if the login
  worked.
- `redirect_url`: The URL that completes the login when the browser of the user opens it. If the
  API refused the login, it leads to a page that shows the error.
- `token`: The token in `redirect_url` of `t:permitio_models:elements_login/0`. It works once and
  for a short time: the browser that opens the URL gets a session cookie for it. The methods of
  `elements` do not take it, see `elements_token` of `t:permitio_models:elements_login/0`.
""".
-type elements_login() :: #{
    elements_token := permitio:hidden(binary()) | null,
    error := binary() | null,
    error_code := integer() | null,
    extra := binary() | null,
    redirect_url := permitio:hidden(binary()),
    token := permitio:hidden(binary()) | null
}.

-doc """
A part of `t:permitio_models:elements_config_create/0`, `t:permitio_models:elements_config_read/0`
or `t:permitio_models:elements_config_update/0`.

- `user_management`: Shows the users of a tenant, and changes their roles.
- `audit_log`: Shows the audit log of a tenant.
- `approval_flow`: Users ask for a role with it, which makes an access request.
- `operation_approval`: Users ask with it for the approval of one operation.
- `approval_management`: Reviewers approve or deny the operation approvals of users with it.

A reply can have a value that is newer than this list.
""".
-type elements_type() :: binary().

-doc """
Sent by `permitio_environments:copy/4` or `permitio_environments:start_copy/4`.

- `conflict_strategy`: Action to take when detecting a conflict when copying. Only applies to
  copying into an existing environment. The API uses `"fail"` if it is left out.
- `delete_target_only_condition_sets`: Only applies to copying into an existing environment.
  Delete the target environment's condition sets whose key the source environment does not have
  and that `scope` selects (with the same matching as the copy), together with their rules; a
  resource set is selected only when its resource is copied. Autogenerated condition sets are
  never deleted, and the copy fails with 409 instead of deleting a condition set that has a
  descendant which would not itself be deleted. Requires permission to delete condition sets in
  the target; in a policy-guarded target a guarded condition set is not deleted (the copy fails
  with 403, or 503 if the guard cannot be reached). Off by default: without it, neither conflict
  strategy deletes condition sets. The API uses `false` if it is left out.
- `scope`: Filters to include and exclude copied objects.
- `target_environment`: If copying a new environment, the environment configuration. If copying to
  an existing environment, the environment identifier.
""".
-type environment_copy() :: #{
    conflict_strategy => environment_copy_conflict_strategy(),
    delete_target_only_condition_sets => boolean(),
    scope => environment_copy_scope(),
    target_environment := environment_copy_target()
}.

-doc """
A part of `t:permitio_models:environment_copy/0`.

- `fail`: The copy changes nothing and fails if it finds a conflict. A role that both environments
  have is not a conflict by itself: it can get more permissions, see
  `permitio_environments:copy/4`.
- `overwrite`: An object of the source environment replaces the one that the target environment
  has.

A reply can have a value that is newer than this list.
""".
-type environment_copy_conflict_strategy() :: binary().

-doc """
A part of `t:permitio_models:environment_copy/0`.

- `custom_policies`: Custom policies to copy. These patterns match the policy files' paths with
  Unix shell-style wildcards (`*`, `?`, `[...]`).
- `resource_sets`: Resource sets to copy.
- `resources`: Resources to copy.
- `roles`: Roles to copy.
- `user_sets`: User sets to copy.
""".
-type environment_copy_scope() :: #{
    custom_policies => environment_copy_scope_filters(),
    resource_sets => environment_copy_scope_filters(),
    resources => environment_copy_scope_filters(),
    roles => environment_copy_scope_filters(),
    user_sets => environment_copy_scope_filters()
}.

-doc """
A part of `t:permitio_models:environment_copy_scope/0`.

- `exclude`: Objects to exclude: an object whose key matches any of these patterns is not copied,
  even when an include pattern matches it. Patterns match object keys case-sensitively; `*` is the
  only wildcard, and `_`, `%` and `\` match themselves. `custom_policies` patterns match file
  paths instead. The API uses `[]` if it is left out.
- `include`: Objects to include: an object is included when its key matches any of these patterns,
  or when none is given. Patterns match object keys case-sensitively; `*` is the only wildcard,
  and `_`, `%` and `\` match themselves. `custom_policies` patterns match file paths instead. The
  API uses `[]` if it is left out.
""".
-type environment_copy_scope_filters() :: #{
    exclude => [binary()],
    include => [binary()]
}.

-doc """
A part of `t:permitio_models:environment_copy/0`.

- `existing`: Identifier of an existing environment to copy into.
- `new_environment`: Description of the environment to create. This environment must not already
  exist.
""".
-type environment_copy_target() :: #{
    existing => binary(),
    new_environment => environment_create()
}.

-doc """
Sent by `permitio_environments:create/3`.

- `custom_branch_name`: when using gitops feature, an optional branch name for the environment.
- `description`: an optional longer description of the environment.
- `jwks`: jwks for element frontend only login.
- `key`: A URL-friendly name of the environment (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the environment.
- `name`: The name of the environment.
- `settings`: the settings for this environment.
""".
-type environment_create() :: #{
    custom_branch_name => binary(),
    description => binary(),
    jwks => jwks_config(),
    key := binary(),
    name := binary(),
    settings => json_object() | permitio:hidden(json_object())
}.

-doc """
Returned by `permitio_environments:copy/4`, `permitio_environments:create/3`,
`permitio_environments:get/3` and 2 more.

- `created_at`: Date and time when the environment was created (ISO_8601 format).
- `custom_branch_name`: when using gitops feature, an optional branch name for the environment.
- `description`: an optional longer description of the environment.
- `email_configuration`: Only `permitio_environments:get/3` and `permitio_environments:list/2`
  return it.
- `id`: Unique id of the environment.
- `jwks`: jwks for element frontend only login.
- `jwks_unpinned`: Read-only. Which of `jwks.issuer` and `jwks.audience` this environment leaves
  unset: Elements login takes each of those from the token itself, so it checks nothing, and any
  application whose tokens the same JWKS signs can log in. On a JWKS that must pin both (Firebase
  Auth's always; a shared IdP host, such as Entra ID or Google, once the deployment refuses
  unpinned shared configs) Elements login and invite approval are refused instead. Empty when both
  are set or no JWKS is configured.
- `key`: A URL-friendly name of the environment (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the environment.
- `name`: The name of the environment.
- `organization_id`: Unique id of the organization that the environment belongs to.
- `project_id`: Unique id of the project that the environment belongs to.
- `settings`: the settings for this environment.
- `updated_at`: Date and time when the environment was last updated/modified (ISO_8601 format).
""".
-type environment_read() :: #{
    created_at := binary(),
    custom_branch_name := binary() | null,
    description := binary() | null,
    email_configuration := binary() | null,
    id := binary(),
    jwks := jwks_config() | null,
    jwks_unpinned := [binary()] | null,
    key := binary(),
    name := binary(),
    organization_id := binary(),
    project_id := binary(),
    settings := permitio:hidden(#{binary() => json()}) | null,
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:environment_with_statistics/0`.

- `has_decision_logs`: Whether the environment has decision logs. It is also `false` if the API
  key may not read them.
- `mau`: How many users were active in the current calendar month.
- `policies`: How many actions the resources have, all counted together.
- `resources`: How many resources there are, without the built-in ones.
- `roles`: How many roles there are, without the built-in one.
- `tenants`: How many tenants there are.
- `users`: How many users there are, active or not.
""".
-type environment_statistics() :: #{
    has_decision_logs := boolean(),
    mau := integer(),
    policies := integer(),
    resources := integer(),
    roles := integer(),
    tenants := integer(),
    users := integer()
}.

-doc """
Sent by `permitio_environments:update/4`.

- `custom_branch_name`: when using gitops feature, an optional branch name for the environment.
  `null` clears it.
- `description`: an optional longer description of the environment. `null` clears it.
- `jwks`: jwks for element frontend only login. `null` clears it.
- `name`: The name of the environment.
- `settings`: the settings for this environment. `null` clears it.
""".
-type environment_update() :: #{
    custom_branch_name => binary() | null,
    description => binary() | null,
    jwks => jwks_config() | null,
    name => binary(),
    settings => json_object() | permitio:hidden(json_object()) | null
}.

-doc """
Returned by `permitio_environments:stats/3`.

- `created_at`: Date and time when the environment was created (ISO_8601 format).
- `custom_branch_name`: when using gitops feature, an optional branch name for the environment.
- `description`: an optional longer description of the environment.
- `id`: Unique id of the environment.
- `jwks`: jwks for element frontend only login.
- `jwks_unpinned`: Read-only. Which of `jwks.issuer` and `jwks.audience` this environment leaves
  unset: Elements login takes each of those from the token itself, so it checks nothing, and any
  application whose tokens the same JWKS signs can log in. On a JWKS that must pin both (Firebase
  Auth's always; a shared IdP host, such as Entra ID or Google, once the deployment refuses
  unpinned shared configs) Elements login and invite approval are refused instead. Empty when both
  are set or no JWKS is configured.
- `key`: A URL-friendly name of the environment (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the environment.
- `name`: The name of the environment.
- `organization_id`: Unique id of the organization that the environment belongs to.
- `pdp_configs`: The configurations of the PDPs of the environment, without their API keys.
- `project_id`: Unique id of the project that the environment belongs to.
- `settings`: the settings for this environment.
- `stats`: The numbers of the environment, such as those of its users and roles.
- `updated_at`: Date and time when the environment was last updated/modified (ISO_8601 format).
""".
-type environment_with_statistics() :: #{
    created_at := binary(),
    custom_branch_name := binary() | null,
    description := binary() | null,
    id := binary(),
    jwks := jwks_config() | null,
    jwks_unpinned := [binary()] | null,
    key := binary(),
    name := binary(),
    organization_id := binary(),
    pdp_configs := [pdp_config_read()],
    project_id := binary(),
    settings := permitio:hidden(#{binary() => json()}) | null,
    stats := environment_statistics(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:task_result_environment_read/0` or
`t:permitio_models:task_result_policy_guard_scope_read/0`.

- `additional_info`: More about the error, such as the fields that exist already. Its form depends
  on the error, and it can be null.
- `error_code`: The kind of the error. Use it in your code, and not the text of `message`.
- `id`: The ID of this one error. Give it to the support of Permit when you ask about it.
- `message`: What went wrong, for people to read. It can be empty.
- `support_link`: The URL of a page where you get help. It can be null.
- `title`: The error in a few words.
""".
-type error_details() :: #{
    additional_info := permitio:hidden(json()) | null,
    error_code := api_error_code(),
    id := binary(),
    message := binary(),
    support_link := binary() | null,
    title := binary()
}.

-doc """
Sent by `permitio_groups:assign_role_to_group/3` or `permitio_groups:remove_role_from_group/3`.

- `resource`: The resource key or id that the role belongs to.
- `resource_instance`: The key of the resource instance that the role is for, not its ID.
- `role`: The role key or id that will be assigned to the group.
- `tenant`: The group's tenant, by key or id. Not used: assigning or removing the role always acts
  in the group's own tenant, whatever this field says.
""".
-type group_add_role() :: #{
    resource := binary(),
    resource_instance := binary(),
    role := binary(),
    tenant := binary()
}.

-doc """
Sent by `permitio_groups:assign_user_to_group/4` or `permitio_groups:remove_user_from_group/4`.

- `tenant`: The group's tenant, by key or id. Not used: assigning or removing the user always acts
  in the group's own tenant, whatever this field says. The user need not already belong to that
  tenant: assigning grants the same membership as assigning the group's `member` role through role
  assignments.
""".
-type group_assign_user() :: #{
    tenant := binary()
}.

-doc """
Sent by `permitio_groups:join_group/3` or `permitio_groups:leave_group/3`.

- `group_instance_key`: Either the unique id of the group, or its resource instance key alone,
  such as `support`, not `team:support`.
""".
-type group_assignment() :: #{
    group_instance_key := binary()
}.

-doc """
Sent by `permitio_groups:create/2`.

- `group_instance_key`: The key of the new group without its resource type, such as `support`, not
  `team:support`.
- `group_resource_type_key`: The key of the resource type that the group belongs to. The API uses
  `"group"` if it is left out.
- `group_tenant`: The tenant key or id that the group belongs to.
""".
-type group_create() :: #{
    group_instance_key := binary(),
    group_resource_type_key => binary(),
    group_tenant := binary()
}.

-doc """
Returned by `permitio_groups:get/2`, `permitio_groups:list/2`, `permitio_groups:list_children/2`
and 1 more.

- `group_instance_key`: The key of the group without its resource type, such as `support`. A call
  takes the key alone only for a group of the type `group`. For another type, put the type in
  front, such as `team:support`.
- `group_resource_type_key`: The key of the resource type that the group belongs to.
- `group_tenant`: The tenant key or id that the group belongs to.
- `id`: In the results of `permitio_groups:list_children/2` and `permitio_groups:list_parents/2`,
  this is the ID of the relationship between the two groups, not of the group. Use the key of the
  group there.
""".
-type group_read() :: #{
    group_instance_key := binary(),
    group_resource_type_key := binary() | null,
    group_tenant := binary(),
    id := binary()
}.

-doc """
Returned by `permitio_groups:list_roles/2`.

Early access: it can change, also in a minor release.

- `key`: The key of the role, such as `editor`.
- `resource`: The resource type of the object that the role is on.
- `resource_instance`: The object that the role is on.
""".
-type group_role_read() :: #{
    key := binary(),
    resource := group_role_resource(),
    resource_instance := group_role_resource()
}.

-doc """
A part of `t:permitio_models:group_role_read/0`.

Early access: it can change, also in a minor release.

- `id`: The ID of the resource type or of the object.
- `key`: The key alone: `document` for a resource type, or `budget` for an object.
""".
-type group_role_resource() :: #{
    id := binary(),
    key := binary()
}.

-doc """
Returned by `permitio_groups:list_users/2`.

Early access: it can change, also in a minor release.

- `id`: The ID of the user.
- `key`: The key of the user, which `permitio_users:get/2` takes.
""".
-type group_user_read() :: #{
    id := binary(),
    key := binary()
}.

-doc """
Returned by `permitio_groups:assign_role_to_group/3`, `permitio_groups:assign_user_to_group/4`,
`permitio_groups:create/2` and 1 more. It holds no ID. Name the group in a call by its type and
its key, such as `team:support`, see `group_instance_key` of
`t:permitio_models:group_with_members/0`.

- `assigned_roles`: List of roles that are assigned to this group.
- `group_instance_key`: The key of the group without its resource type, such as `support`. A call
  takes the key alone only for a group of the type `group`. For another type, put the type in
  front, such as `team:support`.
- `group_resource_type_key`: The key of the resource type that the group belongs to.
- `group_tenant`: The tenant key or id that the group belongs to.
- `users`: List of user ids that are assigned to this group.
""".
-type group_with_members() :: #{
    assigned_roles := [binary()] | null,
    group_instance_key := binary(),
    group_resource_type_key := binary() | null,
    group_tenant := binary(),
    users := [binary()] | null
}.

-doc """
A part of `t:permitio_models:jwks_config/0`.

- `keys`: The keys to match against the request headers: public keys only. A key carrying a
  private member (`d`, `p`, `q`, `dp`, `dq`, `qi`, `oth`, `k`), or a symmetric `oct` key, is
  refused on write, except that an update may send back a key exactly as stored. Reads show each
  key without those members and leave `oct` keys out.
""".
-type jwks() :: #{
    keys := [json_object()]
}.

-doc """
A part of `t:permitio_models:environment_create/0`, `t:permitio_models:environment_read/0`,
`t:permitio_models:environment_update/0` and 1 more. A config that the API returned does not send
its null fields back. To copy it to another environment, build a new config and clear those
fields. Otherwise the other environment can keep its own values.

In a reply too, a field with `=>` is not in the map if it has no value.

- `audience`: The audience an Elements user JWT's 'aud' claim must contain; with a list, a token
  naming at least one of them is accepted. When set, a token minted for any other audience is
  rejected. Setting it alone does not check the issuer: on Entra ID set `issuer` too, or a token
  another tenant issued for this audience is accepted. Cognito access tokens carry no 'aud' (they
  carry `client_id`), so only Cognito ID tokens pass when it is set. Required on the same
  shared-host and Firebase Auth configs as `issuer` (see its description). An update whose `jwks`
  omits it keeps the stored value; send null to clear it. `null` clears it.
- `issuer`: The 'iss' claim an Elements user JWT must carry, compared exactly (an Auth0 issuer
  ends in '/'); with a list, a token from any one of them is accepted. When set, a token from any
  other issuer is rejected. Set it, together with `audience`, whenever the JWKS's keys also sign
  tokens for other applications: Entra ID (any `login.microsoftonline.com` JWKS URL,
  tenant-specific ones included, because Entra's signing keys are shared by every tenant), Google,
  Apple, or an Auth0 or Cognito tenant other applications use. For a `url` on one of those shared
  hosts (Entra, Google, Apple, Salesforce, LinkedIn, Facebook) both are required when the config
  is created or its `url` is set or changed, and by an update that leaves `user_key_claim` set and
  changes it, this or `audience`. On Firebase Auth's JWKS (any URL whose last path segment is
  `securetoken@system.gserviceaccount.com` or `sessionCookiePublicKeys`, in any case) both are
  required on those writes, and Elements login and invite approval are refused until both are set:
  `issuer` 'https://securetoken.google.com/&lt;project-id&gt;' (session cookies:
  'https://session.firebase.google.com/&lt;project-id&gt;') and `audience` '&lt;project-id&gt;'. A
  value left unset is taken from the token itself, so it checks nothing. An update whose `jwks`
  omits it keeps the stored value; send null to clear it. `null` clears it.
- `jwks`: The public keys of your identity provider. They are used only without a `url` of
  `t:permitio_models:jwks_config/0`, and stay the same when your provider changes its keys. A
  config needs one of the two.
- `ttl`: If you leave it out, it is 600, also in an update.

  JWKS cache TTL (in seconds). `null` clears it.
- `url`: An `https` URL that returns the public keys of your identity provider, as an object with
  `keys`. With a URL, the keys in `jwks` of `t:permitio_models:jwks_config/0` are not used. A
  config needs one of the two.
- `user_key_claim`: The claim of an Elements user JWT whose value is the Permit user key; unset
  means 'sub'. Elements login and invite approval read the user key from this claim only: a
  request's own `user_key_claim` is accepted only when omitted, 'sub', or equal to this one, and
  is otherwise rejected. The claim's value must be a non-empty string or an integer (read as its
  decimal string; a boolean, or a number with a fraction or exponent, is rejected); 'email' is
  accepted only from a token whose 'email_verified' is the JSON boolean true (that check applies
  only to a claim named exactly 'email'; tokens without 'email_verified', such as Entra ID's, or
  with the string 'true', as Sign in with Apple has sent, cannot use it, and an email-keyed user
  changes key when the IdP email changes). Name only a claim your IdP sets: claims the end user or
  the client can set (an OIDC 'nonce', 'name', 'aud', ...) are refused, and a custom claim filled
  from metadata the user can edit is just as unsafe. An update whose `jwks` omits it keeps the
  stored value; send null to clear it. On a shared IdP host (Entra ID, Google, ...), an update
  that leaves it set and changes it, `issuer` or `audience` needs both of those set, so neither
  can be cleared while it is set. Removing the whole config (`jwks: null`) removes it too, so a
  config created again keys users on 'sub' until it is set again. `null` clears it.
""".
-type jwks_config() :: #{
    audience => [binary()] | null,
    issuer => [binary()] | null,
    jwks => jwks(),
    ttl => integer() | null,
    url => binary(),
    user_key_claim => binary() | null
}.

-doc """
A part of `t:permitio_models:proxy_config_create/0` or `t:permitio_models:proxy_config_read/0`.

In a reply too, a field with `=>` is not in the map if it has no value.

- `action`: The action to match against the request action.
- `headers`: The headers to match against the request headers. The API uses `{}` if it is left
  out.
- `http_method`: The HTTP method to match against the request method.
- `priority`: The priority of the mapping rule. The higher the priority, the higher the
  precedence.
- `resource`: The resource to match against the request resource.
- `url`: The URL to match against the request URL.
- `url_type`: The URL type to match against the request URL can be, 'regex' or none.
""".
-type mapping_rule() :: #{
    action => binary(),
    headers =>
        #{atom() | binary() => binary()}
        | permitio:hidden(#{atom() | binary() => binary()}),
    http_method := mapping_rule_http_method(),
    priority => integer(),
    resource := binary(),
    url := binary(),
    url_type => mapping_rule_url_type()
}.

-doc """
A part of `t:permitio_models:mapping_rule/0` or `t:permitio_models:mapping_rule_update/0`.

- `get`: `GET` requests.
- `post`: `POST` requests.
- `put`: `PUT` requests.
- `patch`: `PATCH` requests.
- `delete`: `DELETE` requests.
- `head`: `HEAD` requests.
- `options`: `OPTIONS` requests.

A reply can have a value that is newer than this list.
""".
-type mapping_rule_http_method() :: binary().

-doc """
A part of `t:permitio_models:proxy_config_update/0`.

- `action`: The action to match against the request action.
- `headers`: The headers to match against the request headers.
- `http_method`: The HTTP method to match against the request method.
- `priority`: The priority of the mapping rule. The higher the priority, the higher the
  precedence.
- `resource`: The resource to match against the request resource.
- `should_delete`: If true, this mapping rule will be deleted during update.
- `url`: The URL to match against the request URL.
- `url_type`: The URL type to match against the request URL can be, 'regex' or none.
""".
-type mapping_rule_update() :: #{
    action => binary(),
    headers =>
        #{atom() | binary() => binary()}
        | permitio:hidden(#{atom() | binary() => binary()}),
    http_method := mapping_rule_http_method(),
    priority => integer(),
    resource := binary(),
    should_delete => boolean(),
    url := binary(),
    url_type => mapping_rule_url_type()
}.

-doc """
A value of `url_type`.

- `regex`: The URL of the rule is a regular expression, which has to match from the start of the
  URL. End it with `$` to match the whole URL.

A reply can have a value that is newer than this list.
""".
-type mapping_rule_url_type() :: binary().

-doc """
A part of `t:permitio_models:api_key_create/0` or `t:permitio_models:api_key_read/0`.

- `admin`: Also gives access to others and takes it away, such as with members and API keys.
- `write`: Reads, creates, changes and deletes, but does not give access to others.
- `read`: Only reads.
- `no_access`: No access at all.

A reply can have a value that is newer than this list.
""".
-type member_access_level() :: binary().

-doc """
Sent by `permitio_role_assignments:bulk_assign/2`.

- `fail`: The call fails if a user does not exist, and assigns nothing.
- `ignore`: Skips the assignments whose user does not exist.
- `create`: Creates the users that do not exist, and assigns the roles to them.

A reply can have a value that is newer than this list.
""".
-type missing_user_policy() :: binary().

-doc """
A part of `t:permitio_models:operation_approval_user_create/0`.

Early access: it can change, also in a minor release.

- `resource`: resource id or key that the user is requesting operation approval for.
- `resource_instance`: resource instance id or key that the user is requesting operation approval
  for.
- `tenant`: tenant id or key that the user is requesting operation approval for.
""".
-type operation_approval_create_details() :: #{
    resource := binary(),
    resource_instance => binary(),
    tenant := binary()
}.

-doc """
A part of `t:permitio_models:operation_approval_list_item/0` or
`t:permitio_models:operation_approval_read/0`.

Early access: it can change, also in a minor release.

- `elements_config_id`: element config id or key that the user is requesting operation approval
  from.
- `resource`: resource id or key that the user is requesting operation approval for.
- `resource_instance`: resource instance id or key that the user is requesting operation approval
  for.
- `tenant`: tenant id or key that the user is requesting operation approval for.
""".
-type operation_approval_details() :: #{
    elements_config_id := binary() | null,
    resource := binary(),
    resource_instance := binary(),
    tenant := binary()
}.

-doc """
Returned by `permitio_elements:list_operation_approvals/4`.

Early access: it can change, also in a minor release.

- `details`: details of the operation approval, including the resource and tenant.
- `created_at`: Date and time when the operation approval was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the operation approval belongs to.
- `id`: Unique id of the operation approval.
- `organization_id`: Unique id of the organization that the operation approval belongs to.
- `project_id`: Unique id of the project that the operation approval belongs to.
- `reason`: Optional business justification provided by the user requesting operation approval.
- `requesting_user_email`: email of the user that is requesting the approval.
- `requesting_user_first_name`: first name of the user that is requesting the approval.
- `requesting_user_id`: optional id of the user that is requesting the approval.
- `requesting_user_last_name`: last name of the user that is requesting the approval.
- `resource_instance_key`: key of the resource instance that the user is requesting operation
  approval for.
- `resource_key`: key of the resource that the user is requesting operation approval for.
- `reviewed_at`: when the operation approval was reviewed.
- `reviewer_comment`: comment provided by the reviewer_user_id.
- `reviewer_user_id`: Optional id of the user who review the operation approval.
- `status`: current status of the operation approval.
- `type`: Always `operation_approval`: a user asks for the approval of one operation.
- `updated_at`: Date and time when the operation approval was last updated/modified (ISO_8601
  format).
""".
-type operation_approval_list_item() :: #{
    details := operation_approval_details(),
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    reason := binary() | null,
    requesting_user_email := permitio:hidden(binary()) | null,
    requesting_user_first_name := permitio:hidden(binary()) | null,
    requesting_user_id := binary(),
    requesting_user_last_name := permitio:hidden(binary()) | null,
    resource_instance_key := binary() | null,
    resource_key := binary() | null,
    reviewed_at := binary() | null,
    reviewer_comment := binary() | null,
    reviewer_user_id := binary() | null,
    status := request_status(),
    type := request_type(),
    updated_at := binary()
}.

-doc """
Returned by `permitio_elements:approve_operation_approval/5`,
`permitio_elements:cancel_operation_approval/4`, `permitio_elements:create_operation_approval/4`
and 3 more.

Early access: it can change, also in a minor release.

- `details`: details of the operation approval, including the resource and tenant.
- `created_at`: Date and time when the operation approval was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the operation approval belongs to.
- `id`: Unique id of the operation approval.
- `organization_id`: Unique id of the organization that the operation approval belongs to.
- `project_id`: Unique id of the project that the operation approval belongs to.
- `reason`: Optional business justification provided by the user requesting operation approval.
- `requesting_user_id`: optional id of the user that is requesting the approval.
- `reviewed_at`: when the operation approval was reviewed.
- `reviewer_comment`: comment provided by the reviewer_user_id.
- `reviewer_user_id`: Optional id of the user who review the operation approval.
- `status`: current status of the operation approval.
- `type`: Always `operation_approval`: a user asks for the approval of one operation.
- `updated_at`: Date and time when the operation approval was last updated/modified (ISO_8601
  format).
""".
-type operation_approval_read() :: #{
    details := operation_approval_details(),
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    reason := binary() | null,
    requesting_user_id := binary(),
    reviewed_at := binary() | null,
    reviewer_comment := binary() | null,
    reviewer_user_id := binary() | null,
    status := request_status(),
    type := request_type(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_elements:approve_operation_approval/5`,
`permitio_elements:deny_operation_approval/5` or
`permitio_elements:update_operation_approval_reviewer/5`.

Early access: it can change, also in a minor release.

- `reviewer_comment`: If you leave it out, the API removes the comment of an earlier review.

  comment provided by the reviewer_user_id.
""".
-type operation_approval_review() :: #{
    reviewer_comment => binary()
}.

-doc """
Sent by `permitio_elements:create_operation_approval/4`.

Early access: it can change, also in a minor release.

- `details`: details of the operation approval, including the resource and tenant.
- `reason`: Optional business justification provided by the user requesting operation approval.
""".
-type operation_approval_user_create() :: #{
    details := operation_approval_create_details(),
    reason => binary()
}.

-doc """
Returned by `permitio_pdps:list/1`. It does not have the API key of the PDP.
`permitio_api_keys:get_environment_key/3` returns the key of the environment.

- `debug_audit_logs`: Whether debug audit logs are enabled or not.
- `environment_id`: Unique id of the environment that the pdp_config belongs to.
- `id`: The ID of the configuration, which `permitio_pdps:refresh_pdp/3` takes.
- `min_pdp_version`: The minimum image version of PDP that can connect to this config.
- `name`: The name of the configuration, for people to read. It can be null.
- `num_shards`: Into how many shards the data of the PDP is split, at least 2. Null if it is not
  split.
- `organization_id`: Unique id of the organization that the pdp_config belongs to.
- `project_id`: Unique id of the project that the pdp_config belongs to.
""".
-type pdp_config_read() :: #{
    debug_audit_logs := boolean(),
    environment_id := binary(),
    id := binary(),
    min_pdp_version := binary() | null,
    name := binary() | null,
    num_shards := integer() | null,
    organization_id := binary(),
    project_id := binary()
}.

-doc """
Sent by `permitio_pdps:refresh/2` or `permitio_pdps:refresh_pdp/3`.

- `reason`: An optional reason for the refresh, for people to read. The logs of the PDP show it.
- `shard_id`: The shard to refresh, for a PDP whose data is split into shards. Without it, all
  shards are refreshed.
""".
-type pdp_data_refresh_request() :: #{
    reason => binary(),
    shard_id => integer()
}.

-doc """
Returned by `permitio_pdps:refresh/2` or `permitio_pdps:refresh_pdp/3`.

- `pdp_ids`: The ids of the PDP configurations that were targeted by this refresh.
- `update_id`: The ID of this refresh. A refresh of several PDPs sends an update with an ID of its
  own to each one.
""".
-type pdp_data_refresh_response() :: #{
    pdp_ids := [binary()],
    update_id := binary()
}.

-doc """
A part of `t:permitio_models:elements_config_read/0`.

Early access: it can change, also in a minor release.

- `id`: Unique id of the role.
- `key`: A URL-friendly name of the role (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the role.
- `name`: The name of the role that has the level.
- `resource_id`: Unique id of the resource.
""".
-type permission_level_role_read() :: #{
    id := binary(),
    key := binary(),
    name := binary(),
    resource_id := binary()
}.

-doc """
A part of `t:permitio_models:policy_guard_rule_create/0`,
`t:permitio_models:policy_guard_rule_item/0` or `t:permitio_models:policy_guard_rule_read/0`.

Early access: it can change, also in a minor release.

- `attribute`: Only the name of the attribute, such as `team`, and not `user.team` or
  `resource.team`. Use only letters, digits, `-` and `_`.

  The attribute of the condition set.
- `key`: The key of the condition set.
- `operator`: The operator of the condition set.
- `value`: The value of the condition set.
""".
-type policy_guard_condition_set() :: #{
    attribute := binary(),
    key := binary(),
    operator := binary(),
    value := binary()
}.

-doc """
Sent by `permitio_policy_guards:create_rule/3`.

Early access: it can change, also in a minor release.

- `action_key`: The key of the action.
- `is_allowed`: If True, the permission will be allowed for the role in the policy guard across
  all projects within the policy scope, and the permission will be locked from further editing.
- `resource_key`: The key of the resource.
- `resource_set`: The resource set that the permission will be applied to.
- `role_key`: The key of the role.
- `user_set`: The user set that the permission will be applied to.
""".
-type policy_guard_rule_create() :: #{
    action_key := binary(),
    is_allowed := boolean(),
    resource_key := binary(),
    resource_set => policy_guard_condition_set(),
    role_key => binary(),
    user_set => policy_guard_condition_set()
}.

-doc """
Sent by `permitio_policy_guards:delete_rule/3`.

Early access: it can change, also in a minor release.

- `action_key`: The key of the action.
- `resource_key`: The key of the resource.
- `resource_set`: The resource set that the permission will be applied to.
- `role_key`: The key of the role.
- `user_set`: The user set that the permission will be applied to.
""".
-type policy_guard_rule_item() :: #{
    action_key := binary(),
    resource_key := binary(),
    resource_set => policy_guard_condition_set(),
    role_key => binary(),
    user_set => policy_guard_condition_set()
}.

-doc """
Returned by `permitio_policy_guards:list_rules/2`.

Early access: it can change, also in a minor release.

- `action_key`: The key of the action.
- `id`: Unique id of the policy guard rule.
- `is_allowed`: If True, the permission will be allowed for the role in the policy guard across
  all projects within the policy scope, and the permission will be locked from further editing.
- `organization_id`: Unique id of the organization that the policy guard rule belongs to.
- `resource_key`: The key of the resource.
- `resource_set`: The resource set that the permission will be applied to.
- `role_key`: The key of the role.
- `scope_id`: The unique identifier of the policy guard.
- `user_set`: The user set that the permission will be applied to.
""".
-type policy_guard_rule_read() :: #{
    action_key := binary(),
    id := binary(),
    is_allowed := boolean(),
    organization_id := binary(),
    resource_key := binary(),
    resource_set := policy_guard_condition_set() | null,
    role_key := binary() | null,
    scope_id := binary(),
    user_set := policy_guard_condition_set() | null
}.

-doc """
Sent by `permitio_policy_guards:associate_project/3` or
`permitio_policy_guards:disassociate_project/3`.

Early access: it can change, also in a minor release.

- `project_id`: The key or ID of the project.
""".
-type policy_guard_scope_associate() :: #{
    project_id := binary()
}.

-doc """
Sent by `permitio_policy_guards:create_scope/2`.

Early access: it can change, also in a minor release.

- `key`: The unique key of the policy guard scope.
- `policy_guard_scope_details`: list of projects that this policy guard is assigned to. The API
  uses `[]` if it is left out.
""".
-type policy_guard_scope_create() :: #{
    key := binary(),
    policy_guard_scope_details => [policy_guard_scope_detail_create()]
}.

-doc """
A part of `t:permitio_models:policy_guard_scope_read/0`.

Early access: it can change, also in a minor release.

- `project_id`: Unique id of the project that the policy guard scope is assigned to.
""".
-type policy_guard_scope_detail() :: #{
    project_id := binary()
}.

-doc """
A part of `t:permitio_models:policy_guard_scope_create/0`.

Early access: it can change, also in a minor release.

- `project_id`: The key or ID of the project.
""".
-type policy_guard_scope_detail_create() :: #{
    project_id := binary()
}.

-doc """
Returned by `permitio_policy_guards:create_scope/2`, `permitio_policy_guards:get_scope/2` or
`permitio_policy_guards:list_scopes/1`.

Early access: it can change, also in a minor release.

- `id`: Unique id of the policy guard scope.
- `key`: The unique key of the policy guard scope.
- `organization_id`: Unique id of the organization that the policy guard scope belongs to.
- `policy_guard_scope_details`: list of projects that this policy guard is assigned to.
""".
-type policy_guard_scope_read() :: #{
    id := binary(),
    key := binary(),
    organization_id := binary(),
    policy_guard_scope_details := [policy_guard_scope_detail()]
}.

-doc """
Sent by `permitio_projects:create/2`.

- `active_policy_repo_id`: the id of the policy repo to use for this project.
- `description`: a longer description outlining the project objectives.
- `initial_environments`: The initial environments to create for this project. By default,
  'Development' and 'Production' are created, specify \[\] (empty list) to skip that. The API uses
  `[{"key": "dev", "name": "Development"}, {"key": "production", "name": "Production"}]` if it is
  left out.
- `key`: A URL-friendly name of the project (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the project.
- `name`: The name of the project.
- `settings`: the settings for this project.
- `urn_namespace`: Optional namespace for URNs. If empty, URNs will be generated from project key.
""".
-type project_create() :: #{
    active_policy_repo_id => binary(),
    description => binary(),
    initial_environments => [environment_create()],
    key := binary(),
    name := binary(),
    settings => json_object() | permitio:hidden(json_object()),
    urn_namespace => binary()
}.

-doc """
Returned by `permitio_projects:create/2`, `permitio_projects:get/2`, `permitio_projects:list/1`
and 1 more.

- `active_policy_repo_id`: the id of the policy repo to use for this project.
- `created_at`: Date and time when the project was created (ISO_8601 format).
- `description`: a longer description outlining the project objectives.
- `id`: Unique id of the project.
- `key`: A URL-friendly name of the project (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the project.
- `name`: The name of the project.
- `organization_id`: Unique id of the organization that the project belongs to.
- `settings`: the settings for this project.
- `updated_at`: Date and time when the project was last updated/modified (ISO_8601 format).
- `urn_namespace`: Optional namespace for URNs. If empty, URNs will be generated from project key.
""".
-type project_read() :: #{
    active_policy_repo_id := binary() | null,
    created_at := binary(),
    description := binary() | null,
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    settings := permitio:hidden(#{binary() => json()}) | null,
    updated_at := binary(),
    urn_namespace := binary() | null
}.

-doc """
Sent by `permitio_projects:update/3`.

- `active_policy_repo_id`: the id of the policy repo to use for this project. `null` clears it.
- `description`: a longer description outlining the project objectives. `null` clears it.
- `name`: The name of the project.
- `settings`: the settings for this project. `null` clears it.
""".
-type project_update() :: #{
    active_policy_repo_id => binary() | null,
    description => binary() | null,
    name => binary(),
    settings => json_object() | permitio:hidden(json_object()) | null
}.

-doc """
Sent by `permitio_proxy_configs:create/2`.

- `auth_mechanism`: Proxy config auth mechanism will define the authentication mechanism that will
  be used to authenticate the request.

  Bearer injects the secret into the Authorization header as a Bearer token,

  Basic injects the secret into the Authorization header as a Basic user:password,

  Headers injects plain headers into the request. `null` clears it. The API uses `"Bearer"` if it
  is left out.
- `key`: Proxy Config is set to enable the Permit Proxy to make proxied requests as part of the
  Frontend AuthZ.
- `mapping_rules`: Proxy config mapping rules will include the rules that will be used to map the
  request to the backend service by a URL and a http method. The API uses `[]` if it is left out.
- `name`: The name of the proxy config, for example: 'Stripe API'.
- `secret`: Proxy config secret is set to enable the Permit Proxy to make proxied requests to the
  backend service. Responses carry it to a caller who may update the proxy config, and as
  `********` to any other; sending `********` back in an update keeps the stored secret, so
  `********` itself cannot be set as the secret. `null` clears it.
""".
-type proxy_config_create() :: #{
    auth_mechanism => auth_mechanism() | null,
    key := binary(),
    mapping_rules => [mapping_rule()],
    name := binary(),
    secret :=
        permitio_proxy_configs:secret()
        | permitio:hidden(permitio_proxy_configs:secret())
        | null
}.

-doc """
Returned by `permitio_proxy_configs:create/2`, `permitio_proxy_configs:get/2`,
`permitio_proxy_configs:list/1` and 1 more.

- `auth_mechanism`: Proxy config auth mechanism will define the authentication mechanism that will
  be used to authenticate the request.

  Bearer injects the secret into the Authorization header as a Bearer token,

  Basic injects the secret into the Authorization header as a Basic user:password,

  Headers injects plain headers into the request.
- `created_at`: Date and time when the proxy config was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the proxy config belongs to.
- `id`: Unique id of the proxy config.
- `key`: Proxy Config is set to enable the Permit Proxy to make proxied requests as part of the
  Frontend AuthZ.
- `mapping_rules`: Proxy config mapping rules will include the rules that will be used to map the
  request to the backend service by a URL and a http method.
- `name`: The name of the proxy config, for example: 'Stripe API'.
- `organization_id`: Unique id of the organization that the proxy config belongs to.
- `project_id`: Unique id of the project that the proxy config belongs to.
- `secret`: Proxy config secret is set to enable the Permit Proxy to make proxied requests to the
  backend service. Responses carry it to a caller who may update the proxy config, and as
  `********` to any other; sending `********` back in an update keeps the stored secret, so
  `********` itself cannot be set as the secret.
- `updated_at`: Date and time when the proxy config was last updated/modified (ISO_8601 format).
""".
-type proxy_config_read() :: #{
    auth_mechanism := auth_mechanism() | null,
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    key := binary(),
    mapping_rules := [mapping_rule()],
    name := binary(),
    organization_id := binary(),
    project_id := binary(),
    secret := permitio:hidden(permitio_proxy_configs:secret()) | null,
    updated_at := binary()
}.

-doc """
Sent by `permitio_proxy_configs:update/3`.

- `auth_mechanism`: Proxy config auth mechanism will define the authentication mechanism that will
  be used to authenticate the request.

  Bearer injects the secret into the Authorization header as a Bearer token,

  Basic injects the secret into the Authorization header as a Basic user:password,

  Headers injects plain headers into the request. `null` clears it.
- `mapping_rules`: Proxy config mapping rules, with optional should_delete flag to indicate
  deletion.
- `name`: The name of the proxy config, for example: 'Stripe API'.
- `secret`: Proxy config secret is set to enable the Permit Proxy to make proxied requests to the
  backend service. Responses carry it to a caller who may update the proxy config, and as
  `********` to any other; sending `********` back in an update keeps the stored secret, so
  `********` itself cannot be set as the secret. `null` clears it.
""".
-type proxy_config_update() :: #{
    auth_mechanism => auth_mechanism() | null,
    mapping_rules => [mapping_rule_update()],
    name => binary(),
    secret =>
        permitio_proxy_configs:secret()
        | permitio:hidden(permitio_proxy_configs:secret())
        | null
}.

-doc """
A part of `t:permitio_models:resource_read/0`.

- `resource`: The resource key.
- `resource_id`: Unique id of the related resource.
""".
-type relation_block_read() :: #{
    resource := binary(),
    resource_id := binary()
}.

-doc """
Sent by `permitio_resource_relations:create/3`.

- `description`: An optional longer description of what this relation represents in your system.
- `key`: A URL-friendly name of the relation (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the relation.
- `name`: The name of the relation.
- `subject_resource`: The subject resource ID or key.
""".
-type relation_create() :: #{
    description => binary(),
    key := binary(),
    name := binary(),
    subject_resource := binary()
}.

-doc """
Returned by `permitio_resource_relations:create/3`, `permitio_resource_relations:get/3` or
`permitio_resource_relations:list/2`.

- `created_at`: Date and time when the relation was created (ISO_8601 format).
- `description`: An optional longer description of what this relation represents in your system.
- `environment_id`: Unique id of the environment that the relation belongs to.
- `id`: Unique id of the relation.
- `key`: A URL-friendly name of the relation (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the relation.
- `name`: The name of the relation.
- `object_resource`: The object resource key.
- `object_resource_id`: The object resource id.
- `organization_id`: Unique id of the organization that the relation belongs to.
- `project_id`: Unique id of the project that the relation belongs to.
- `subject_resource`: The subject resource ID or key.
- `subject_resource_id`: The subject resource id.
- `updated_at`: Date and time when the relation was last updated/modified (ISO_8601 format).
""".
-type relation_read() :: #{
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    name := binary(),
    object_resource := binary(),
    object_resource_id := binary(),
    organization_id := binary(),
    project_id := binary(),
    subject_resource := binary(),
    subject_resource_id := binary(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:relationship_tuple_detailed_read/0`.

- `description`: An optional longer description of what this relation represents in your system.
- `key`: A URL-friendly name of the relation (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the relation.
- `name`: The name of the relation.
""".
-type relation_summary() :: #{
    description := binary() | null,
    key := binary(),
    name := binary()
}.

-doc """
Sent by `permitio_relationship_tuples:bulk_create/2` or `permitio_relationship_tuples:create/2`.

- `object_key`: the resource instance on which the new relation is assigned (accepts either the
  resource instance id or resource_key:resource_instance_key).
- `relation`: the relation to assign between the subject and object.
- `subject`: the resource instance assigned the new relation (accepts either the resource instance
  id or resource_key:resource_instance_key).
- `tenant`: The tenant of the subject and the object, which must be in the same tenant. It is
  required if neither exists, and both are then created in it. If both exist, it is not used. If
  only one exists, the other is created in the tenant of that one, so give that tenant or none.
  The API creates only an instance that you name by its type and its key, such as
  `document:budget`, and not one that you name by its ID. Takes a key or an ID, but
  `permitio_relationship_tuples:bulk_create/2` takes only a key if neither exists. The tuple that
  `permitio_relationship_tuples:create/2` returns names the tenant that both are in.
""".
-type relationship_tuple_create() :: #{
    object_key := binary(),
    relation := binary(),
    subject := binary(),
    tenant => binary()
}.

-doc """
Sent by `permitio_relationship_tuples:bulk_delete/2` or `permitio_relationship_tuples:delete/2`.

- `object_key`: the resource instance on which the new relation is assigned (accepts either the
  resource instance id or resource_key:resource_instance_key).
- `relation`: The key of the relation, not its ID.

  the relation to assign between the subject and object.
- `subject`: the resource instance assigned the new relation (accepts either the resource instance
  id or resource_key:resource_instance_key).
""".
-type relationship_tuple_delete() :: #{
    object_key := binary(),
    relation := binary(),
    subject := binary()
}.

-doc """
Returned by `permitio_relationship_tuples:list_detailed/2`.

- `created_at`: Date and time when the relationship tuple was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the relationship tuple belongs to.
- `id`: Unique id of the relationship tuple.
- `object_key`: resource_key:resource_instance_key of the object.
- `object_details`: The object details of the relationship tuple.
- `object_id`: Unique id of the object (null = all resources of this type).
- `organization_id`: Unique id of the organization that the relationship tuple belongs to.
- `project_id`: Unique id of the project that the relationship tuple belongs to.
- `relation`: key of the assigned relation.
- `relation_details`: The relation details of the relationship tuple.
- `relation_id`: Unique id of the relation.
- `subject`: resource_key:resource_instance_key of the subject.
- `subject_details`: The subject details of the relationship tuple.
- `subject_id`: Unique id of the subject.
- `tenant`: The tenant the relationship tuple is associated with.
- `tenant_details`: The tenant details of the relationship tuple.
- `tenant_id`: Unique id of the tenant.
- `updated_at`: Date and time when the relationship tuple was created (ISO_8601 format).
""".
-type relationship_tuple_detailed_read() :: #{
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    object_key := binary(),
    object_details := resource_instance_summary() | null,
    object_id := binary() | null,
    organization_id := binary(),
    project_id := binary(),
    relation := binary(),
    relation_details := relation_summary() | null,
    relation_id := binary(),
    subject := binary(),
    subject_details := resource_instance_summary() | null,
    subject_id := binary(),
    tenant := binary(),
    tenant_details := tenant_summary() | null,
    tenant_id := binary(),
    updated_at := binary()
}.

-doc """
Returned by `permitio_relationship_tuples:create/2` or `permitio_relationship_tuples:list/2`.

- `created_at`: Date and time when the relationship tuple was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the relationship tuple belongs to.
- `id`: Unique id of the relationship tuple.
- `object_key`: resource_key:resource_instance_key of the object.
- `object_id`: Unique id of the object (null = all resources of this type).
- `organization_id`: Unique id of the organization that the relationship tuple belongs to.
- `project_id`: Unique id of the project that the relationship tuple belongs to.
- `relation`: key of the assigned relation.
- `relation_id`: Unique id of the relation.
- `subject`: resource_key:resource_instance_key of the subject.
- `subject_id`: Unique id of the subject.
- `tenant`: The tenant the relationship tuple is associated with.
- `tenant_id`: Unique id of the tenant.
- `updated_at`: Date and time when the relationship tuple was created (ISO_8601 format).
""".
-type relationship_tuple_read() :: #{
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    object_key := binary(),
    object_id := binary() | null,
    organization_id := binary(),
    project_id := binary(),
    relation := binary(),
    relation_id := binary(),
    subject := binary(),
    subject_id := binary(),
    tenant := binary(),
    tenant_id := binary(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:resource_instance_detailed_read/0`.

- `object_key`: resource_key:resource_instance_key of the object.
- `relation`: key of the assigned relation.
- `subject`: resource_key:resource_instance_key of the subject.
""".
-type relationship_tuple_summary() :: #{
    object_key := binary(),
    relation := binary(),
    subject := binary()
}.

-doc """
A part of `t:permitio_models:condition_set_render_issue_read/0`.

- `opa_check`: OPA, the policy engine, refuses the policy that the conditions give.
- `unreadable`: Permit cannot read the stored conditions of the set or of one of its parents.
- `portability`: The conditions give a policy that not every PDP can load.
- `too_large`: The conditions of the set and of its parents are too large together.

A reply can have a value that is newer than this list.
""".
-type render_issue_code() :: binary().

-doc """
Sent by `permitio_access_requests:list/3`, `permitio_elements:list_access_requests/4` or
`permitio_elements:list_operation_approvals/4`.

- `pending`: Nobody has approved, denied or canceled the request yet.
- `approved`: A reviewer approved the request. The user of an access request then has the role.
- `denied`: A reviewer denied the request.
- `canceled`: The user who made the request took it back.

A reply can have a value that is newer than this list.
""".
-type request_status() :: binary().

-doc """
A part of `t:permitio_models:access_request_list_item/0`,
`t:permitio_models:access_request_read/0`, `t:permitio_models:operation_approval_list_item/0` and
1 more.

- `access_request`: A user asks for a role.
- `operation_approval`: A user asks for the approval of one operation.

A reply can have a value that is newer than this list.
""".
-type request_type() :: binary().

-doc """
Sent by `permitio_resource_actions:create/3`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this action. To filter a list by them, see `permitio_resource_actions:list/3`.
- `description`: An optional longer description of what this action represents in your system.
- `key`: A URL-friendly name of the action (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the action.
- `name`: The name of the action.
""".
-type resource_action_create() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    description => binary(),
    key := binary(),
    name := binary()
}.

-doc """
Sent by `permitio_resource_action_groups:create/3`.

- `actions`: The keys of the actions in the group, such as `read`. If you leave it out, the group
  has none. The API uses `[]` if it is left out.
- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this action group. To filter a list by them, see
  `permitio_resource_action_groups:list/3`.
- `description`: An optional longer description of what this action group represents in your
  system.
- `key`: A URL-friendly name of the action group (i.e: slug). You will be able to query later
  using this key instead of the id (UUID) of the action group.
- `name`: The name of the action group.
""".
-type resource_action_group_create() :: #{
    actions => [binary()],
    attributes => json_object() | permitio:hidden(json_object()),
    description => binary(),
    key := binary(),
    name := binary()
}.

-doc """
Returned by `permitio_resource_action_groups:create/3`, `permitio_resource_action_groups:get/3`,
`permitio_resource_action_groups:list/3` and 1 more.

- `actions`: The keys of the actions in the group, such as `read`.
- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this action group. To filter a list by them, see
  `permitio_resource_action_groups:list/3`.
- `created_at`: Date and time when the action group was created (ISO_8601 format).
- `description`: An optional longer description of what this action group represents in your
  system.
- `environment_id`: Unique id of the environment that the action group belongs to.
- `id`: Unique id of the action group.
- `key`: A URL-friendly name of the action group (i.e: slug). You will be able to query later
  using this key instead of the id (UUID) of the action group.
- `name`: The name of the action group.
- `organization_id`: Unique id of the organization that the action group belongs to.
- `project_id`: Unique id of the project that the action group belongs to.
- `resource_id`: Unique id of the resource that the action group belongs to.
- `updated_at`: Date and time when the action group was last updated/modified (ISO_8601 format).
""".
-type resource_action_group_read() :: #{
    actions := [binary()],
    attributes := permitio:hidden(#{binary() => json()}) | null,
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    project_id := binary(),
    resource_id := binary(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_resource_action_groups:update/4`.

- `actions`: The keys of all actions that the group is to have, such as `read`. If you leave it
  out, the actions stay as they are. An empty list removes all of them.
- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this action group. To filter a list by them, see
  `permitio_resource_action_groups:list/3`. `null` clears it.
- `description`: An optional longer description of what this action group represents in your
  system. `null` clears it.
- `name`: The name of the action group.
""".
-type resource_action_group_update() :: #{
    actions => [binary()],
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    name => binary()
}.

-doc """
Returned by `permitio_resource_actions:create/3`, `permitio_resource_actions:get/3`,
`permitio_resource_actions:list/3` and 1 more.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this action. To filter a list by them, see `permitio_resource_actions:list/3`.
- `created_at`: Date and time when the action was created (ISO_8601 format).
- `description`: An optional longer description of what this action represents in your system.
- `environment_id`: Unique id of the environment that the action belongs to.
- `id`: Unique id of the action.
- `key`: A URL-friendly name of the action (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the action.
- `name`: The name of the action.
- `organization_id`: Unique id of the organization that the action belongs to.
- `permission_name`: The name of the action, prefixed by the resource the action is acting upon.
- `project_id`: Unique id of the project that the action belongs to.
- `resource_id`: Unique id of the resource that the action belongs to.
- `updated_at`: Date and time when the action was last updated/modified (ISO_8601 format).
""".
-type resource_action_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}) | null,
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    permission_name := binary(),
    project_id := binary(),
    resource_id := binary(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_resource_actions:update/4`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this action. To filter a list by them, see `permitio_resource_actions:list/3`.
  `null` clears it.
- `description`: An optional longer description of what this action represents in your system.
  `null` clears it.
- `name`: The name of the action.
""".
-type resource_action_update() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    name => binary()
}.

-doc """
Sent by `permitio_resource_attributes:create/3` or `permitio_user_attributes:create/2`.

- `description`: An optional longer description of what this attribute represents in your system.
- `key`: A URL-friendly name of the attribute (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the attribute.
- `type`: The type of the attribute, we currently support: `bool`, `number` (ints, floats), `time`
  (a timestamp), `string`, `array`, `json`, `object`, and `object_array` (a list of objects).
""".
-type resource_attribute_create() :: #{
    description => binary(),
    key := binary(),
    type := attribute_type()
}.

-doc """
Returned by `permitio_resource_attributes:create/3`, `permitio_resource_attributes:get/3`,
`permitio_resource_attributes:list/2` and 5 more.

- `built_in`: Whether the attribute is built-in, and managed by the Permit system.
- `created_at`: Date and time when the attribute was created (ISO_8601 format).
- `description`: An optional longer description of what this attribute represents in your system.
- `environment_id`: Unique id of the environment that the attribute belongs to.
- `id`: Unique id of the attribute.
- `key`: A URL-friendly name of the attribute (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the attribute.
- `organization_id`: Unique id of the organization that the attribute belongs to.
- `project_id`: Unique id of the project that the attribute belongs to.
- `resource_id`: Unique id of the resource that the attribute belongs to.
- `resource_key`: A URL-friendly name of the resource (i.e: slug). You will be able to query later
  using this key instead of the id (UUID) of the resource.
- `type`: The type of the attribute, we currently support: `bool`, `number` (ints, floats), `time`
  (a timestamp), `string`, `array`, `json`, `object`, and `object_array` (a list of objects).
- `updated_at`: Date and time when the attribute was last updated/modified (ISO_8601 format).
""".
-type resource_attribute_read() :: #{
    built_in := boolean(),
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    organization_id := binary(),
    project_id := binary(),
    resource_id := binary(),
    resource_key := binary(),
    type := attribute_type(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_resource_attributes:update/4` or `permitio_user_attributes:update/3`.

- `description`: An optional longer description of what this attribute represents in your system.
  `null` clears it.
- `type`: The type of the attribute, we currently support: `bool`, `number` (ints, floats), `time`
  (a timestamp), `string`, `array`, `json`, `object`, and `object_array` (a list of objects).
""".
-type resource_attribute_update() :: #{
    description => binary() | null,
    type => attribute_type()
}.

-doc """
Sent by `permitio_resources:create/2`.

- `actions`: Each entry has the key of an action, such as `read`, and its definition.

  An actions definition block, typically contained within a resource type definition block. The
  actions represent the ways you can interact with a protected resource.
- `attributes`: Attributes that each resource of this type defines, and can be used in your ABAC
  policies.
- `description`: An optional longer description of what this resource represents in your system.
- `key`: A URL-friendly name of the resource (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the resource.
- `name`: The name of the resource.
- `relations`: Relations to other resources. The key is the relation key, and the value is the
  related resource.
- `roles`: Roles defined on this resource. The key is the role name, and the value contains the
  role properties such as granted permissions, base roles, etc.
- `type_attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this resource. To filter a list by them, see `permitio_resources:list/2`.
- `urn`: The \[URN\](https://en.wikipedia.org/wiki/Uniform_Resource_Name) (Uniform Resource Name)
  of the resource.
""".
-type resource_create() :: #{
    actions := #{atom() | binary() => action_block_editable()},
    attributes => #{atom() | binary() => attribute_block_editable()},
    description => binary(),
    key := binary(),
    name := binary(),
    relations => #{atom() | binary() => binary()},
    roles => #{atom() | binary() => role_block_editable()},
    type_attributes => json_object(),
    urn => binary()
}.

-doc """
Sent by `permitio_resource_instances:bulk_replace/2` or `permitio_resource_instances:create/2`.

- `attributes`: Arbitrary resource attributes that will be used to enforce attribute-based access
  control policies.
- `key`: A unique identifier by which Permit will identify the resource instance for permission
  checks. You will later pass this identifier to the `permit.check()` API. A key can be anything:
  for example the resource db id, a url slug, a UUID or anything else as long as it's unique on
  your end. The resource instance key must be url-friendly.
- `resource`: the \*key\* of the resource (type) of this resource instance. For example: if this
  resource instance is the annual budget document, the key of the resource might be `document`.
- `tenant`: the \*key\* of the tenant that this resource belongs to, used to enforce tenant
  boundaries in multi-tenant apps.
""".
-type resource_instance_create() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    key := binary(),
    resource := binary(),
    tenant := binary()
}.

-doc """
Returned by `permitio_resource_instances:list_detailed/2`.

- `attributes`: Arbitrary resource attributes that will be used to enforce attribute-based access
  control policies.
- `created_at`: Date and time when the resource instance was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the resource instance belongs to.
- `id`: Unique id of the resource instance.
- `key`: A unique identifier by which Permit will identify the resource instance for permission
  checks. You will later pass this identifier to the `permit.check()` API. A key can be anything:
  for example the resource db id, a url slug, a UUID or anything else as long as it's unique on
  your end. The resource instance key must be url-friendly.
- `organization_id`: Unique id of the organization that the resource instance belongs to.
- `project_id`: Unique id of the project that the resource instance belongs to.
- `relationships`: The relationships of the resource instance.
- `resource`: the \*key\* of the resource (type) of this resource instance. For example: if this
  resource instance is the annual budget document, the key of the resource might be `document`.
- `resource_id`: Unique id of the resource.
- `tenant`: the \*key\* of the tenant that this resource belongs to, used to enforce tenant
  boundaries in multi-tenant apps.
- `tenant_id`: Unique id of the tenant.
- `updated_at`: Date and time when the resource instance was created (ISO_8601 format).
""".
-type resource_instance_detailed_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    key := binary(),
    organization_id := binary(),
    project_id := binary(),
    relationships := [relationship_tuple_summary()],
    resource := binary(),
    resource_id := binary(),
    tenant := binary(),
    tenant_id := binary(),
    updated_at := binary()
}.

-doc """
Returned by `permitio_resource_instances:create/2`, `permitio_resource_instances:get/2`,
`permitio_resource_instances:list/2` and 1 more.

- `attributes`: Arbitrary resource attributes that will be used to enforce attribute-based access
  control policies.
- `created_at`: Date and time when the resource instance was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the resource instance belongs to.
- `id`: Unique id of the resource instance.
- `key`: A unique identifier by which Permit will identify the resource instance for permission
  checks. You will later pass this identifier to the `permit.check()` API. A key can be anything:
  for example the resource db id, a url slug, a UUID or anything else as long as it's unique on
  your end. The resource instance key must be url-friendly.
- `organization_id`: Unique id of the organization that the resource instance belongs to.
- `project_id`: Unique id of the project that the resource instance belongs to.
- `resource`: the \*key\* of the resource (type) of this resource instance. For example: if this
  resource instance is the annual budget document, the key of the resource might be `document`.
- `resource_id`: the id of the resource (type) of this resource instance.
- `tenant`: the \*key\* of the tenant that this resource belongs to, used to enforce tenant
  boundaries in multi-tenant apps.
- `tenant_id`: the id of the tenant of this resource instance.
- `updated_at`: Date and time when the resource instance was last updated/modified (ISO_8601
  format).
""".
-type resource_instance_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    key := binary(),
    organization_id := binary(),
    project_id := binary(),
    resource := binary(),
    resource_id := binary(),
    tenant := binary(),
    tenant_id := binary(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:relationship_tuple_detailed_read/0`.

- `attributes`: Arbitrary resource attributes that will be used to enforce attribute-based access
  control policies.
- `key`: A unique identifier by which Permit will identify the resource instance for permission
  checks. You will later pass this identifier to the `permit.check()` API. A key can be anything:
  for example the resource db id, a url slug, a UUID or anything else as long as it's unique on
  your end. The resource instance key must be url-friendly.
- `resource`: the \*key\* of the resource (type) of this resource instance. For example: if this
  resource instance is the annual budget document, the key of the resource might be `document`.
- `tenant`: the \*key\* of the tenant that this resource belongs to, used to enforce tenant
  boundaries in multi-tenant apps.
""".
-type resource_instance_summary() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    key := binary(),
    resource := binary(),
    tenant := binary()
}.

-doc """
Sent by `permitio_resource_instances:update/3`.

- `attributes`: Arbitrary resource attributes that will be used to enforce attribute-based access
  control policies. `null` clears it.
""".
-type resource_instance_update() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null
}.

-doc """
Returned by `permitio_resources:create/2`, `permitio_resources:get/2`, `permitio_resources:list/2`
and 2 more.

- `action_groups`: The key of each action group of the resource, with the keys of its actions.
  Empty if there is no group.
- `actions`: An actions definition block, typically contained within a resource type definition
  block. The actions represent the ways you can interact with a protected resource.
- `attributes`: Attributes that each resource of this type defines, and can be used in your ABAC
  policies.
- `created_at`: Date and time when the resource was created (ISO_8601 format).
- `description`: An optional longer description of what this resource represents in your system.
- `environment_id`: Unique id of the environment that the resource belongs to.
- `id`: Unique id of the resource.
- `key`: A URL-friendly name of the resource (i.e: slug). You will be able to query later using
  this key instead of the id (UUID) of the resource.
- `name`: The name of the resource.
- `organization_id`: Unique id of the organization that the resource belongs to.
- `project_id`: Unique id of the project that the resource belongs to.
- `relations`: A relations definition block, typically contained within a resource type definition
  block. The relations represents the ways you can interact with a protected resource.
- `roles`: Roles defined on this resource. The key is the role name, and the value contains the
  role properties such as granted permissions, etc.
- `type_attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this resource. To filter a list by them, see `permitio_resources:list/2`.
- `updated_at`: Date and time when the resource was last updated/modified (ISO_8601 format).
- `urn`: The \[URN\](https://en.wikipedia.org/wiki/Uniform_Resource_Name) (Uniform Resource Name)
  of the resource.
""".
-type resource_read() :: #{
    action_groups := #{binary() => [binary()]},
    actions := #{binary() => action_block_read()},
    attributes := #{binary() => attribute_block_read()} | null,
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    project_id := binary(),
    relations := #{binary() => relation_block_read()},
    roles := #{binary() => resource_role_read()} | null,
    type_attributes := #{binary() => json()} | null,
    updated_at := binary(),
    urn := binary() | null
}.

-doc """
Sent by `permitio_resources:replace/3`.

- `actions`: Each entry has the key of an action, such as `read`, and its definition.

  An actions definition block, typically contained within a resource type definition block. The
  actions represent the ways you can interact with a protected resource.
- `attributes`: Attributes that each resource of this type defines, and can be used in your ABAC
  policies.
- `description`: An optional longer description of what this resource represents in your system.
  `null` clears it.
- `name`: The name of the resource.
- `relations`: Relations to other resources. The key is the relation key, and the value is the
  related resource.
- `roles`: Roles defined on this resource. The key is the role name, and the value contains the
  role properties such as granted permissions, base roles, etc.
- `type_attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this resource. To filter a list by them, see `permitio_resources:list/2`. `null`
  clears it.
- `urn`: The \[URN\](https://en.wikipedia.org/wiki/Uniform_Resource_Name) (Uniform Resource Name)
  of the resource.
""".
-type resource_replace() :: #{
    actions := #{atom() | binary() => action_block_editable()},
    attributes => #{atom() | binary() => attribute_block_editable()},
    description => binary() | null,
    name := binary(),
    relations => #{atom() | binary() => binary()},
    roles => #{atom() | binary() => role_block_editable()},
    type_attributes => json_object() | null,
    urn => binary()
}.

-doc """
Sent by `permitio_resource_roles:create/3`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role.
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance.
- `key`: A URL-friendly name of the role (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the role.
- `name`: The name of the role.
- `permissions`: list of action keys and action group keys that define what actions this role is
  permitted to do.
""".
-type resource_role_create() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    description => binary(),
    extended_roles => [binary()],
    granted_to => derived_role_block_edit(),
    key := binary(),
    name := binary(),
    permissions => [binary()]
}.

-doc """
Returned by `permitio_resource_roles:ancestors/3`, `permitio_resource_roles:assign_permissions/4`,
`permitio_resource_roles:create/3` and 5 more.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role.
- `created_at`: Date and time when the role was created (ISO_8601 format).
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it.
- `environment_id`: Unique id of the environment that the role belongs to.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance.
- `id`: Unique id of the role.
- `key`: A URL-friendly name of the role (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the role.
- `name`: The name of the role.
- `organization_id`: Unique id of the organization that the role belongs to.
- `permissions`: list of action keys and action group keys that define what actions this resource
  role is permitted to do.
- `project_id`: Unique id of the project that the role belongs to.
- `resource`: The unique resource key that the role belongs to.
- `resource_id`: Unique id of the resource that the role belongs to.
- `updated_at`: Date and time when the role was last updated/modified (ISO_8601 format).
""".
-type resource_role_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}) | null,
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    extended_roles := [binary()],
    granted_to := derived_role_block_read() | null,
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    permissions := [binary()] | null,
    project_id := binary(),
    resource := binary(),
    resource_id := binary(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_resource_roles:update/4`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role. `null` clears it.
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it. `null` clears it.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance. `null` clears it.
- `name`: The name of the role.
- `permissions`: list of action keys and action group keys that define what actions this resource
  role is permitted to do.
""".
-type resource_role_update() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    extended_roles => [binary()],
    granted_to => derived_role_block_edit() | null,
    name => binary(),
    permissions => [binary()]
}.

-doc """
Sent by `permitio_resources:update/3`.

- `actions`: Each entry has the key of an action, such as `read`, and its definition.

  An actions definition block, typically contained within a resource type definition block. The
  actions represent the ways you can interact with a protected resource.
- `attributes`: Attributes that each resource of this type defines, and can be used in your ABAC
  policies.
- `description`: An optional longer description of what this resource represents in your system.
  `null` clears it.
- `name`: The name of the resource.
- `relations`: Relations to other resources. The key is the relation key, and the value is the
  related resource.
- `roles`: Roles defined on this resource. The key is the role name, and the value contains the
  role properties such as granted permissions, base roles, etc.
- `type_attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this resource. To filter a list by them, see `permitio_resources:list/2`. `null`
  clears it.
- `urn`: The \[URN\](https://en.wikipedia.org/wiki/Uniform_Resource_Name) (Uniform Resource Name)
  of the resource.
""".
-type resource_update() :: #{
    actions => #{atom() | binary() => action_block_editable()},
    attributes => #{atom() | binary() => attribute_block_editable()},
    description => binary() | null,
    name => binary(),
    relations => #{atom() | binary() => binary()},
    roles => #{atom() | binary() => role_block_editable()},
    type_attributes => json_object() | null,
    urn => binary()
}.

-doc """
Sent by `permitio_role_assignments:assign/2` or `permitio_role_assignments:bulk_assign/2`.

- `resource_instance`: the resource instance the role is associated with (accepts either the
  resource instance id or key using this format resource_type:resource_instance). The resource
  instance will be implicitly created if the tenant parameter is specified and the resource
  instance does not exist.
- `role`: the role that will be assigned (accepts either the role id or the role key).
- `tenant`: the tenant the role is associated with (accepts either the tenant id or the tenant
  key).
- `user`: the user the role will be assigned to (accepts either the user id or the user key).
""".
-type role_assignment_create() :: #{
    resource_instance => binary(),
    role := binary(),
    tenant => binary(),
    user := binary()
}.

-doc """
Returned by `permitio_role_assignments:list_detailed/2`.

- `created_at`: Date and time when the role assignment was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the role assignment belongs to.
- `id`: Unique id of the role assignment.
- `organization_id`: Unique id of the organization that the role assignment belongs to.
- `project_id`: Unique id of the project that the role assignment belongs to.
- `resource_instance`: The object that the role is on. Null for a role in the tenant.
- `role`: the role that is assigned.
- `tenant`: the tenant the role is associated with.
- `user`: the user the role is assigned to.
""".
-type role_assignment_detailed_read() :: #{
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    resource_instance := role_assignment_resource_instance() | null,
    role := role_assignment_role(),
    tenant := role_assignment_tenant(),
    user := role_assignment_user()
}.

-doc """
Returned by `permitio_role_assignments:assign/2`, `permitio_role_assignments:list/2` or
`permitio_users:assign_role/3`.

- `created_at`: Date and time when the role assignment was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the role assignment belongs to.
- `id`: Unique id of the role assignment.
- `organization_id`: Unique id of the organization that the role assignment belongs to.
- `project_id`: Unique id of the project that the role assignment belongs to.
- `resource_instance`: the resource instance the role is associated with.
- `resource_instance_id`: Unique id of the resource instance.
- `role`: the role that is assigned.
- `role_id`: Unique id of the role.
- `tenant`: the tenant the role is associated with.
- `tenant_id`: Unique id of the tenant.
- `user`: the user the role is assigned to.
- `user_id`: Unique id of the user.
""".
-type role_assignment_read() :: #{
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    resource_instance := binary() | null,
    resource_instance_id := binary() | null,
    role := binary(),
    role_id := binary(),
    tenant := binary() | null,
    tenant_id := binary(),
    user := binary(),
    user_id := binary()
}.

-doc """
Sent by `permitio_role_assignments:bulk_unassign/2` or `permitio_role_assignments:unassign/2`.

- `resource_instance`: the resource instance the role is associated with (accepts either the
  resource instance id or key using this format resource_type:resource_instance).
- `role`: the role that will be unassigned (accepts either the role id or the role key).
- `tenant`: the tenant the role is associated with (accepts either the tenant id or the tenant
  key).
- `user`: the user the role will be unassigned from (accepts either the user id or the user key).
""".
-type role_assignment_remove() :: #{
    resource_instance => binary(),
    role := binary(),
    tenant := binary(),
    user := binary()
}.

-doc """
A part of `t:permitio_models:role_assignment_detailed_read/0`.

- `attributes`: The attributes of the object, by name.
- `id`: The ID of the resource instance.
- `key`: The key of the object without its type, such as `budget`.
- `resource`: The key of the resource type of the object, such as `document`.
""".
-type role_assignment_resource_instance() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    id := binary(),
    key := binary(),
    resource := binary()
}.

-doc """
A part of `t:permitio_models:role_assignment_detailed_read/0`.

- `id`: The ID of the role.
- `key`: The key of the role, such as `editor`.
- `name`: The name of the role, for people to read.
- `permissions`: What the role allows, each with its resource, such as `document:read`. It can be
  null.
""".
-type role_assignment_role() :: #{
    id := binary(),
    key := binary(),
    name := binary(),
    permissions := [binary()] | null
}.

-doc """
A part of `t:permitio_models:role_assignment_detailed_read/0`.

- `attributes`: The attributes of the tenant, by name.
- `id`: The ID of the tenant.
- `key`: The key of the tenant, which `permitio_tenants:get/2` takes.
- `name`: The name of the tenant, for people to read.
""".
-type role_assignment_tenant() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    id := binary(),
    key := binary(),
    name := binary()
}.

-doc """
A part of `t:permitio_models:role_assignment_detailed_read/0`.

- `attributes`: The attributes of the user, by name.
- `email`: The email of the user. Null if Permit does not have one.
- `first_name`: The first name of the user. Null if Permit does not have one.
- `id`: The ID of the user.
- `key`: The key of the user, which `permitio_users:get/2` takes.
- `last_name`: The last name of the user. Null if Permit does not have one.
""".
-type role_assignment_user() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    email := permitio:hidden(binary()) | null,
    first_name := permitio:hidden(binary()) | null,
    id := binary(),
    key := binary(),
    last_name := permitio:hidden(binary()) | null
}.

-doc """
A part of `t:permitio_models:resource_create/0`, `t:permitio_models:resource_replace/0` or
`t:permitio_models:resource_update/0`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role. `null` clears it.
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it. `null` clears it.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance. `null` clears it.
- `name`: The name of the role.
- `permissions`: list of action keys and action group keys that define what actions this role is
  permitted to do.
""".
-type role_block_editable() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    extended_roles => [binary()],
    granted_to => derived_role_block_edit() | null,
    name := binary(),
    permissions => [binary()]
}.

-doc """
Sent by `permitio_roles:create/2`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role. To filter a list by them, see `permitio_roles:list/2`.
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance.
- `key`: A URL-friendly name of the role (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the role.
- `name`: The name of the role.
- `permissions`: Write each permission with its resource, such as `document:read`. The API refuses
  a key without one, such as `read`.

  list of action keys and action group keys that define what actions this role is permitted to do.
""".
-type role_create() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    description => binary(),
    extended_roles => [binary()],
    granted_to => derived_role_block_edit(),
    key := binary(),
    name := binary(),
    permissions => [binary()]
}.

-doc """
Sent by `permitio_roles:bulk_replace/2`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role. To filter a list by them, see `permitio_roles:list/2`.
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance.
- `key`: A URL-friendly name of the Role (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the Role.
- `name`: The name of the role.
- `permissions`: list of action keys that define what actions this role is permitted to do
  (`resource:action` for a tenant role, the bare action key for a resource role). Action group
  keys are not accepted here; the role's existing action group grants are kept.
- `resource`: The resource key for the role. Optional; for tenant roles, leave empty.
""".
-type role_create_bulk() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    description => binary(),
    extended_roles => [binary()],
    granted_to => derived_role_block_edit(),
    key := binary(),
    name := binary(),
    permissions => [binary()],
    resource => binary()
}.

-doc """
Returned by `permitio_roles:bulk_replace/2`.

- `created`: The keys of the roles that are new: `editor` for a role in the tenants, and
  `document#editor` for a role of a resource.
- `updated`: The keys of the roles that existed already and were replaced, in the same form as in
  `created` of `t:permitio_models:role_create_bulk_operation_result/0`.
""".
-type role_create_bulk_operation_result() :: #{
    created := [binary()],
    updated := [binary()]
}.

-doc """
Sent by `permitio_resource_roles:update_role_derivation_conditions/4`. Returned by
`permitio_resource_roles:update_role_derivation_conditions/4`.

- `no_direct_roles_on_object`: If true, a user who has any direct role on the object does not get
  the derived role there. Direct roles of other users do not count. The SDK sends `false` if it is
  left out.
""".
-type role_derivation_settings() :: #{
    no_direct_roles_on_object => boolean()
}.

-doc """
Returned by `permitio_roles:ancestors/2`, `permitio_roles:assign_permissions/3`,
`permitio_roles:create/2` and 5 more.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role. To filter a list by them, see `permitio_roles:list/2`.
- `created_at`: Date and time when the role was created (ISO_8601 format).
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it.
- `environment_id`: Unique id of the environment that the role belongs to.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance.
- `id`: Unique id of the role.
- `key`: A URL-friendly name of the role (i.e: slug). You will be able to query later using this
  key instead of the id (UUID) of the role.
- `name`: The name of the role.
- `organization_id`: Unique id of the organization that the role belongs to.
- `permissions`: list of action keys and action group keys that define what actions this role is
  permitted to do.
- `project_id`: Unique id of the project that the role belongs to.
- `updated_at`: Date and time when the role was last updated/modified (ISO_8601 format).
""".
-type role_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}) | null,
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    extended_roles := [binary()] | null,
    granted_to := derived_role_block_read() | null,
    id := binary(),
    key := binary(),
    name := binary(),
    organization_id := binary(),
    permissions := [binary()] | null,
    project_id := binary(),
    updated_at := binary()
}.

-doc """
Sent by `permitio_roles:update/3`.

- `attributes`: optional dictionary of key-value pairs that can be used to store arbitrary
  metadata about this role. To filter a list by them, see `permitio_roles:list/2`. `null` clears
  it.
- `description`: optional description string explaining what this role represents, or what
  permissions are granted to it. `null` clears it.
- `extended_roles`: list of role keys that define what roles this role extends. In other words:
  this role will automatically inherit all the permissions of the given roles in this list.
- `granted_to`: The rules that give this role to users who have another role on a related resource
  instance. `null` clears it.
- `name`: The name of the role.
- `permissions`: Write each permission with its resource, such as `document:read`. The API refuses
  a key without one, such as `read`.

  list of action keys and action group keys that define what actions this role is permitted to do.
""".
-type role_update() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    extended_roles => [binary()],
    granted_to => derived_role_block_edit() | null,
    name => binary(),
    permissions => [binary()]
}.

-doc """
Sent by `permitio_users:list/2`.

- `startswith`: The value starts with the searched text.
- `endswith`: The value ends with the searched text.
- `contains`: The searched text is anywhere in the value. The API uses this if the operator is
  left out.

A reply can have a value that is newer than this list.
""".
-type search_operator() :: binary().

-doc """
Returned by `permitio_environments:get_copy_result/4` or `permitio_environments:start_copy/4`.

- `error`: The error details when the task failed.
- `result`: The result of the task when the task finished.
- `status`: The status of the task.
- `task_id`: The unique id of the task.
""".
-type task_result_environment_read() :: #{
    error := error_details() | null,
    result := environment_read() | null,
    status := task_status(),
    task_id := binary()
}.

-doc """
Returned by `permitio_policy_guards:associate_project/3` or
`permitio_policy_guards:create_rule/3`.

Early access: it can change, also in a minor release.

- `error`: The error details when the task failed.
- `result`: The result of the task when the task finished.
- `status`: The status of the task.
- `task_id`: The unique id of the task.
""".
-type task_result_policy_guard_scope_read() :: #{
    error := error_details() | null,
    result := policy_guard_scope_read() | null,
    status := task_status(),
    task_id := binary()
}.

-doc """
A part of `t:permitio_models:task_result_environment_read/0` or
`t:permitio_models:task_result_policy_guard_scope_read/0`.

- `processing`: The task waits or runs. Ask again later.
- `success`: The task is done, and `result` has what it made.
- `failure`: The task failed. `error` says why.
- `cancelled`: The task was stopped before its end.

A reply can have a value that is newer than this list.
""".
-type task_status() :: binary().

-doc """
Sent by `permitio_tenants:bulk_create/2` or `permitio_tenants:create/2`.

- `attributes`: Arbitrary tenant attributes that will be used to enforce attribute-based access
  control policies. The API uses `{}` if it is left out.
- `description`: an optional longer description of the tenant.
- `key`: A unique id by which Permit will identify the tenant. The tenant key must be url-friendly
  (slugified).
- `name`: A descriptive name for the tenant.
""".
-type tenant_create() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    description => binary(),
    key := binary(),
    name := binary()
}.

-doc """
Returned by `permitio_tenants:create/2`, `permitio_tenants:get/2`, `permitio_tenants:list/2` and 1
more.

- `attributes`: Arbitrary tenant attributes that will be used to enforce attribute-based access
  control policies.
- `created_at`: Date and time when the tenant was created (ISO_8601 format).
- `description`: an optional longer description of the tenant.
- `environment_id`: Unique id of the environment that the tenant belongs to.
- `id`: Unique id of the tenant.
- `key`: A unique id by which Permit will identify the tenant. The tenant key must be url-friendly
  (slugified).
- `last_action_at`: The time at which the tenant was created. It does not change afterwards, so do
  not use it as the last activity.
- `name`: A descriptive name for the tenant.
- `organization_id`: Unique id of the organization that the tenant belongs to.
- `project_id`: Unique id of the project that the tenant belongs to.
- `updated_at`: Date and time when the tenant was last updated/modified (ISO_8601 format).
""".
-type tenant_read() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    created_at := binary(),
    description := binary() | null,
    environment_id := binary(),
    id := binary(),
    key := binary(),
    last_action_at := binary(),
    name := binary(),
    organization_id := binary(),
    project_id := binary(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:relationship_tuple_detailed_read/0`.

- `attributes`: Arbitrary tenant attributes that will be used to enforce attribute-based access
  control policies.
- `description`: an optional longer description of the tenant.
- `key`: A unique id by which Permit will identify the tenant. The tenant key must be url-friendly
  (slugified).
- `name`: A descriptive name for the tenant.
""".
-type tenant_summary() :: #{
    attributes := permitio:hidden(#{binary() => json()}),
    description := binary() | null,
    key := binary(),
    name := binary()
}.

-doc """
Sent by `permitio_tenants:update/3`.

- `attributes`: Arbitrary tenant attributes that will be used to enforce attribute-based access
  control policies. `null` clears it.
- `description`: an optional longer description of the tenant. `null` clears it.
- `name`: A descriptive name for the tenant.
""".
-type tenant_update() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    description => binary() | null,
    name => binary()
}.

-doc """
Sent by `permitio_tenants:add_user/3`, `permitio_users:bulk_create/2`,
`permitio_users:bulk_replace/2` and 2 more.

- `attributes`: Arbitrary user attributes that will be used to enforce attribute-based access
  control policies.
- `email`: The email of the user. Permit does not check that it is unique.
- `first_name`: First name of the user.
- `key`: A unique id by which Permit will identify the user for permission checks.
- `last_name`: Last name of the user.
- `role_assignments`: An assignment on a resource instance that does not exist needs the key of a
  tenant. The API does not take an ID of the tenant here, and answers with status 400 if there is
  no tenant.

  List of roles to assign to the user in the environment.
""".
-type user_create() :: #{
    attributes => json_object() | permitio:hidden(json_object()),
    email => binary() | permitio:hidden(binary()),
    first_name => binary() | permitio:hidden(binary()),
    key := binary(),
    last_name => binary() | permitio:hidden(binary()),
    role_assignments => [user_role_create()]
}.

-doc """
A part of `t:permitio_models:user_read/0`.

- `resource_instance_roles`: Empty, also for a user who has such roles, unless you ask
  `permitio_users:list/2` or `permitio_tenants:list_tenant_users/3` for them.
  `permitio_role_assignments:list/2` with the user as the filter returns all roles of a user.
- `roles`: List of roles assigned to the user in that tenant.
- `status`: The status of the user in the tenant. It does not change when the user signs in.
- `tenant`: The tenant key which the user is associated with.
""".
-type user_in_tenant() :: #{
    resource_instance_roles := [user_resource_instance_role()],
    roles := [binary()],
    status := user_status(),
    tenant := binary()
}.

-doc """
Sent by `permitio_user_invites:approve/3`.

- `attributes`: The attributes of the user. The SDK sends `null` if it is left out.
- `email`: The email of the user that is being invited.
- `key`: The key of the user to create, or of the user that exists already. This is not the key of
  the invite.
""".
-type user_invite_approve() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    email := binary() | permitio:hidden(binary()),
    key := binary()
}.

-doc """
Sent by `permitio_user_invites:create/2`.

- `email`: The email of the user that being invited.
- `first_name`: The first name of the user that is being invited. The SDK sends `null` if it is
  left out.
- `key`: The key of the user that is being invited. When set before approval, only a user JWT
  carrying this user key can approve the invite through the Elements approve route; when unset,
  the JWT's verified email must match the invite's. The SDK sends `null` if it is left out.
- `last_name`: The last name of the user that is being invited. The SDK sends `null` if it is left
  out.
- `resource_instance_id`: Leave it out for a role in the tenant. The SDK then sends null, because
  the API requires the field.

  The resource instance id of the user that is being invited.
- `role_id`: The role of the user that is being invited.
- `status`: The status of the user invite.
- `tenant_id`: The tenant id of the user that is being invited.
""".
-type user_invite_create() :: #{
    email := binary() | permitio:hidden(binary()),
    first_name => binary() | permitio:hidden(binary()) | null,
    key => binary() | null,
    last_name => binary() | permitio:hidden(binary()) | null,
    resource_instance_id => binary(),
    role_id := binary(),
    status := user_invite_status(),
    tenant_id := binary()
}.

-doc """
Returned by `permitio_user_invites:create/2`, `permitio_user_invites:get/2`,
`permitio_user_invites:list/2` and 1 more.

- `created_at`: Date and time when the elements_user_invite was created (ISO_8601 format).
- `email`: The email of the user that being invited.
- `environment_id`: Unique id of the environment that the elements_user_invite belongs to.
- `first_name`: The first name of the user that is being invited.
- `id`: Unique id of the elements_user_invite.
- `key`: The key of the user that is being invited. When set before approval, only a user JWT
  carrying this user key can approve the invite through the Elements approve route; when unset,
  the JWT's verified email must match the invite's.
- `last_name`: The last name of the user that is being invited.
- `organization_id`: Unique id of the organization that the elements_user_invite belongs to.
- `project_id`: Unique id of the project that the elements_user_invite belongs to.
- `resource_instance_id`: The resource instance id of the user that is being invited.
- `role_id`: The role of the user that is being invited.
- `status`: The status of the user invite.
- `tenant_id`: The tenant id of the user that is being invited.
- `updated_at`: Date and time when the elements_user_invite was last updated/modified (ISO_8601
  format).
""".
-type user_invite_read() :: #{
    created_at := binary(),
    email := permitio:hidden(binary()),
    environment_id := binary(),
    first_name := permitio:hidden(binary()) | null,
    id := binary(),
    key := binary() | null,
    last_name := permitio:hidden(binary()) | null,
    organization_id := binary(),
    project_id := binary(),
    resource_instance_id := binary() | null,
    role_id := binary(),
    status := user_invite_status(),
    tenant_id := binary(),
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:user_invite_create/0`, `t:permitio_models:user_invite_read/0` or
`t:permitio_models:user_invite_update/0`.

- `pending`: The invite was not approved yet.
- `approved`: The invite was approved. Creating an invite with this status does not create the
  user: use `permitio_user_invites:approve/3`.

A reply can have a value that is newer than this list.
""".
-type user_invite_status() :: binary().

-doc """
Sent by `permitio_user_invites:update/3`.

- `email`: The email of the user that being invited.
- `first_name`: The first name of the user that is being invited. `null` clears it.
- `key`: The key of the user that is being invited. When set before approval, only a user JWT
  carrying this user key can approve the invite through the Elements approve route; when unset,
  the JWT's verified email must match the invite's. `null` clears it.
- `last_name`: The last name of the user that is being invited. `null` clears it.
- `resource_instance_id`: The resource instance id of the user that is being invited. `null`
  clears it.
- `role_id`: The role of the user that is being invited.
- `status`: The status of the user invite.
- `tenant_id`: The tenant id of the user that is being invited.
""".
-type user_invite_update() :: #{
    email := binary() | permitio:hidden(binary()),
    first_name := binary() | permitio:hidden(binary()) | null,
    key := binary() | null,
    last_name := binary() | permitio:hidden(binary()) | null,
    resource_instance_id := binary() | null,
    role_id := binary(),
    status := user_invite_status(),
    tenant_id := binary()
}.

-doc """
Returned by `permitio_tenants:add_user/3`, `permitio_tenants:list_tenant_users/3`,
`permitio_user_invites:approve/3` and 5 more.

- `associated_tenants`: The tenants of the user, also those where the user has no role, each with
  the roles in it. In the results of `permitio_tenants:list_tenant_users/3`, it is that tenant
  alone.
- `attributes`: Arbitrary user attributes that will be used to enforce attribute-based access
  control policies.
- `created_at`: Date and time when the user was created (ISO_8601 format).
- `email`: The email of the user. Permit does not check that it is unique.
- `environment_id`: Unique id of the environment that the user belongs to.
- `first_name`: First name of the user.
- `id`: Unique id of the user.
- `key`: A unique id by which Permit will identify the user for permission checks.
- `last_name`: Last name of the user.
- `organization_id`: Unique id of the organization that the user belongs to.
- `project_id`: Unique id of the project that the user belongs to.
- `roles`: The roles in tenants. For those on resource instances, use
  `permitio_role_assignments:list/2` with the user as the filter.
- `updated_at`: Date and time when the user was last updated/modified (ISO_8601 format).
""".
-type user_read() :: #{
    associated_tenants := [user_in_tenant()],
    attributes := permitio:hidden(#{binary() => json()}),
    created_at := binary(),
    email := permitio:hidden(binary()) | null,
    environment_id := binary(),
    first_name := permitio:hidden(binary()) | null,
    id := binary(),
    key := binary(),
    last_name := permitio:hidden(binary()) | null,
    organization_id := binary(),
    project_id := binary(),
    roles := [user_role()],
    updated_at := binary()
}.

-doc """
A part of `t:permitio_models:user_in_tenant/0`.

- `resource`: The resource type which the role is associated with.
- `resource_instance`: The resource instance key which the role is associated with.
- `role`: The role key of this resource role.
""".
-type user_resource_instance_role() :: #{
    resource := binary(),
    resource_instance := binary(),
    role := binary()
}.

-doc """
A part of `t:permitio_models:user_read/0`.

- `role`: the role that is assigned.
- `tenant`: the tenant the role is associated with.
""".
-type user_role() :: #{
    role := binary(),
    tenant := binary()
}.

-doc """
Sent by `permitio_users:assign_role/3`.

- `resource_instance`: the resource instance the role is associated with (accepts either the
  resource instance id or key using this format resource_type:resource_instance). The resource
  instance will be implicitly created if the tenant parameter is specified and the resource
  instance does not exist.
- `role`: the role that will be assigned (accepts either the role id or the role key).
- `tenant`: the tenant the role is associated with (accepts either the tenant id or the tenant
  key).
""".
-type user_role_create() :: #{
    resource_instance => binary(),
    role := binary(),
    tenant => binary()
}.

-doc """
Sent by `permitio_users:unassign_role/3`.

- `resource_instance`: the resource instance the role is associated with (accepts either the
  resource instance id or key using this format resource_type:resource_instance).
- `role`: the role that will be unassigned (accepts either the role id or the role key).
- `tenant`: the tenant the role is associated with (accepts either the tenant id or the tenant
  key).
""".
-type user_role_remove() :: #{
    resource_instance => binary(),
    role := binary(),
    tenant := binary()
}.

-doc """
A part of `t:permitio_models:user_in_tenant/0`.

- `active`: A reply can have this status for a user who has not signed in, so do not use it to
  find that out.
- `pending`: The status of a user who is added to a tenant. It stays after the user signs in.

A reply can have a value that is newer than this list.
""".
-type user_status() :: binary().

-doc """
Sent by `permitio_users:update/3`.

- `attributes`: Arbitrary user attributes that will be used to enforce attribute-based access
  control policies. `null` clears it.
- `email`: The email of the user. Permit does not check that it is unique. `null` clears it.
- `first_name`: First name of the user. `null` clears it.
- `last_name`: Last name of the user. `null` clears it.
""".
-type user_update() :: #{
    attributes => json_object() | permitio:hidden(json_object()) | null,
    email => binary() | permitio:hidden(binary()) | null,
    first_name => binary() | permitio:hidden(binary()) | null,
    last_name => binary() | permitio:hidden(binary()) | null
}.

-doc """
A part of `t:permitio_models:elements_config_create/0`.

Early access: it can change, also in a minor release.

- `bearer_token`: An optional bearer token to use to authenticate the request.
- `url`: The url to POST the webhook to.
""".
-type webhook_create_with_elements() :: #{
    bearer_token => binary() | permitio:hidden(binary()),
    url := binary() | permitio:hidden(binary())
}.

-doc """
A part of `t:permitio_models:elements_config_read/0`.

Early access: it can change, also in a minor release.

- `created_at`: Date and time when the webhook was created (ISO_8601 format).
- `environment_id`: Unique id of the environment that the webhook belongs to.
- `id`: Unique id of the webhook.
- `organization_id`: Unique id of the organization that the webhook belongs to.
- `project_id`: Unique id of the project that the webhook belongs to.
- `type`: What the webhook is for. It is `elements` for the webhook of an Elements configuration.
- `updated_at`: Date and time when the webhook was last updated/modified (ISO_8601 format).
- `url`: The url to POST the webhook to.
""".
-type webhook_read() :: #{
    created_at := binary(),
    environment_id := binary(),
    id := binary(),
    organization_id := binary(),
    project_id := binary(),
    type := webhook_type(),
    updated_at := binary(),
    url := permitio:hidden(binary())
}.

-doc """
A part of `t:permitio_models:webhook_read/0`.

- `elements`: Permit calls it with the events of a component of Permit Elements.
- `pdp_sync_error`: An older type, for errors in the sync of a PDP. A new webhook cannot have it.

A reply can have a value that is newer than this list.
""".
-type webhook_type() :: binary().

-doc """
A part of `t:permitio_models:elements_config_update/0`.

Early access: it can change, also in a minor release.

- `bearer_token`: If you leave it out, the webhook loses the token that it has.

  An optional bearer token to use to authenticate the request.
- `url`: The url to POST the webhook to.
""".
-type webhook_update() :: #{
    bearer_token => binary() | permitio:hidden(binary()),
    url := binary() | permitio:hidden(binary())
}.
