-module(openapi_routes).
-export([all/0]).

%% Original public operations. Binary arguments are numbered in call order.
%% Each row specifies the function, binary argument count, body kind, verb and request target.
all() ->
    [
        {openapi_api_keys_api, [
            {create_api_key, 0, json, post, <<"/v2/api-key">>},
            {delete_api_key, 1, empty, delete, <<"/v2/api-key/arg1">>},
            {get_api_key, 1, empty, get, <<"/v2/api-key/arg1">>},
            {get_api_key_scope, 0, empty, get, <<"/v2/api-key/scope">>},
            {get_environment_api_key, 2, empty, get, <<"/v2/api-key/arg1/arg2">>},
            {list_api_keys, 0, empty, get, <<"/v2/api-key">>}
        ]},
        {openapi_audit_elements_data_api, [
            {elements_list_audit_logs, 3, empty, get,
                <<"/v2/elements/arg1/arg2/config/arg3/data/audit_logs">>}
        ]},
        {openapi_audit_logs_api, [
            {get_detailed_audit_log, 3, empty, get, <<"/v2/pdps/arg1/arg2/audit_logs/arg3">>},
            {list_audit_logs, 2, empty, get, <<"/v2/pdps/arg1/arg2/audit_logs">>}
        ]},
        {openapi_authentication_api, [
            {dev_login, 0, json, post, <<"/v2/auth/devlogin">>},
            {elements_login_as, 0, json, post, <<"/v2/auth/elements_login_as">>},
            {login, 0, empty, post, <<"/v2/auth/login">>},
            {login_elements, 1, empty, get, <<"/v2/auth/login_elements?token=arg1">>},
            {logout_get, 0, empty, get, <<"/v2/auth/logout">>},
            {logout_post, 0, empty, post, <<"/v2/auth/logout">>},
            {me, 0, empty, get, <<"/v2/auth/me">>},
            {switch_organization, 1, empty, post, <<"/v2/auth/switch_org/arg1">>}
        ]},
        {openapi_condition_set_rules_api, [
            {assign_set_permissions, 2, json, post, <<"/v2/facts/arg1/arg2/set_rules">>},
            {list_set_permissions, 2, empty, get, <<"/v2/facts/arg1/arg2/set_rules">>},
            {unassign_set_permissions, 2, json, delete, <<"/v2/facts/arg1/arg2/set_rules">>}
        ]},
        {openapi_condition_sets_api, [
            {create_condition_set, 2, json, post, <<"/v2/schema/arg1/arg2/condition_sets">>},
            {delete_condition_set, 3, empty, delete,
                <<"/v2/schema/arg1/arg2/condition_sets/arg3">>},
            {get_condition_set, 3, empty, get, <<"/v2/schema/arg1/arg2/condition_sets/arg3">>},
            {list_condition_sets, 2, empty, get, <<"/v2/schema/arg1/arg2/condition_sets">>},
            {update_condition_set, 3, json, patch,
                <<"/v2/schema/arg1/arg2/condition_sets/arg3">>}
        ]},
        {openapi_decision_logs_api, [
            {list_pdp_decision_logs, 3, empty, get, <<"/v2/pdps/arg1/arg2/decision-logs/arg3">>}
        ]},
        {openapi_decision_logs_ingress_api, [
            {insert_opa_decision_logs, 0, json, post, <<"/v2/decision-logs/ingress">>}
        ]},
        {openapi_default_api, [
            {dummy, 0, empty, get, <<"/v2/stress/dummy">>},
            {dummy_db, 0, empty, get, <<"/v2/stress/db/dummy">>},
            {get_organization_v2_stress_db_organization_get, 0, empty, get,
                <<"/v2/stress/db/organization">>},
            {get_organization_with_authn, 0, empty, get, <<"/v2/stress/db/organization_auth">>},
            {get_organization_with_authz, 0, empty, get, <<"/v2/stress/db/organization_authz">>}
        ]},
        {openapi_elements_configs_api, [
            {create_elements_config, 2, json, post, <<"/v2/elements/arg1/arg2/config">>},
            {delete_elements_config, 3, empty, delete, <<"/v2/elements/arg2/arg3/arg1">>},
            {get_elements_config, 3, empty, get, <<"/v2/elements/arg1/arg2/config/arg3">>},
            {get_elements_config_runtime, 3, empty, get,
                <<"/v2/elements/arg1/arg2/config/arg3/runtime">>},
            {get_elements_type_config, 3, empty, get, <<"/v2/elements/arg1/arg2/arg3">>},
            {list_elements_configs, 2, empty, get, <<"/v2/elements/arg1/arg2/config">>},
            {update_elements_config, 3, json, patch, <<"/v2/elements/arg2/arg3/config/arg1">>},
            {update_elements_type_permissions, 3, json, patch,
                <<"/v2/elements/arg2/arg3/arg1">>}
        ]},
        {openapi_environments_api, [
            {create_environment, 1, json, post, <<"/v2/projects/arg1/envs">>},
            {delete_environment, 2, empty, delete, <<"/v2/projects/arg1/envs/arg2">>},
            {get_environment, 2, empty, get, <<"/v2/projects/arg1/envs/arg2">>},
            {list_environments, 1, empty, get, <<"/v2/projects/arg1/envs">>},
            {stats_environments, 2, empty, get, <<"/v2/projects/arg1/envs/arg2/stats">>},
            {update_environment, 2, json, patch, <<"/v2/projects/arg1/envs/arg2">>}
        ]},
        {openapi_instructions_api, [
            {list_language_instructions, 2, empty, get, <<"/v2/arg1/arg2/get_instructions">>}
        ]},
        {openapi_members_api, [
            {delete_organization_member, 1, empty, delete, <<"/v2/members/arg1">>},
            {get_authenticated_member, 0, empty, get, <<"/v2/members/me">>},
            {get_organization_member, 1, empty, get, <<"/v2/members/arg1">>},
            {list_organization_members, 0, empty, get, <<"/v2/members">>},
            {update_organization_member, 1, json, patch, <<"/v2/members/arg1">>}
        ]},
        {openapi_opal_data_api, [
            {get_all_data, 3, empty, get, <<"/v2/internal/opal_data/arg1/arg2/arg3">>},
            {get_data_for_role, 4, empty, get,
                <<"/v2/internal/opal_data/arg1/arg2/arg3/roles/arg4">>},
            {get_data_for_set_rule, 5, empty, get,
                <<"/v2/internal/opal_data/arg1/arg2/arg3/condition_set_rules/arg4/arg5">>},
            {get_data_for_user, 4, empty, get,
                <<"/v2/internal/opal_data/arg1/arg2/arg3/users/arg4">>}
        ]},
        {openapi_organizations_api, [
            {cancel_invite, 2, empty, delete, <<"/v2/orgs/arg1/invites/arg2">>},
            {create_organization, 0, json, post, <<"/v2/orgs">>},
            {delete_organization, 1, empty, delete, <<"/v2/orgs/arg1">>},
            {get_active_organization, 0, empty, get, <<"/v2/orgs/active/org">>},
            {get_organization, 1, empty, get, <<"/v2/orgs/arg1">>},
            {invite_members_to_organization, 1, json, post, <<"/v2/orgs/arg1/invites">>},
            {list_organization_invites, 1, empty, get, <<"/v2/orgs/arg1/invites">>},
            {list_organizations, 0, empty, get, <<"/v2/orgs">>},
            {update_organization, 1, json, patch, <<"/v2/orgs/arg1">>}
        ]},
        {openapi_policy_api, [
            {get_opal_data_sources, 0, empty, get, <<"/v2/opal/data/config">>},
            {get_opal_data_sources_opal_data_config_get, 0, empty, get, <<"/opal/data/config">>}
        ]},
        {openapi_policy_decision_points_api, [
            {get_authenticating_pdp_config_values, 0, json, post, <<"/v2/pdps/me/config">>},
            {get_authenticating_pdp_config_values_legacy, 0, empty, get,
                <<"/v2/pdps/me/config">>},
            {get_pdp_config_values, 3, empty, get,
                <<"/v2/pdps/arg1/arg2/configs/arg3/values">>},
            {list_pdp_configs, 2, empty, get, <<"/v2/pdps/arg1/arg2/configs">>},
            {rotate_pdp_api_key, 3, empty, post,
                <<"/v2/pdps/arg1/arg2/configs/arg3/rotate-api-key">>}
        ]},
        {openapi_policy_git_repositories_api, [
            {activate_policy_repo, 2, empty, put, <<"/v2/projects/arg1/repos/arg2/activate">>},
            {create_policy_repo, 1, json, post, <<"/v2/projects/arg1/repos">>},
            {delete_policy_repo, 2, empty, delete, <<"/v2/projects/arg1/repos/arg2">>},
            {disable_active_policy_repo, 1, empty, put, <<"/v2/projects/arg1/repos/disable">>},
            {get_active_policy_repo, 1, empty, get, <<"/v2/projects/arg1/repos/active">>},
            {get_policy_repo, 2, empty, get, <<"/v2/projects/arg1/repos/arg2">>},
            {list_policy_repos, 1, empty, get, <<"/v2/projects/arg1/repos">>}
        ]},
        {openapi_projects_api, [
            {create_project, 0, json, post, <<"/v2/projects">>},
            {delete_project, 1, empty, delete, <<"/v2/projects/arg1">>},
            {get_project, 1, empty, get, <<"/v2/projects/arg1">>},
            {list_projects, 0, empty, get, <<"/v2/projects">>},
            {update_project, 1, json, patch, <<"/v2/projects/arg1">>}
        ]},
        {openapi_resource_actions_api, [
            {create_resource_action, 3, json, post,
                <<"/v2/schema/arg1/arg2/resources/arg3/actions">>},
            {delete_resource_action, 4, empty, delete,
                <<"/v2/schema/arg1/arg2/resources/arg3/actions/arg4">>},
            {get_resource_action, 4, empty, get,
                <<"/v2/schema/arg1/arg2/resources/arg3/actions/arg4">>},
            {list_resource_actions, 3, empty, get,
                <<"/v2/schema/arg1/arg2/resources/arg3/actions">>},
            {update_resource_action, 4, json, patch,
                <<"/v2/schema/arg1/arg2/resources/arg3/actions/arg4">>}
        ]},
        {openapi_resource_attributes_api, [
            {create_resource_attribute, 3, json, post,
                <<"/v2/schema/arg1/arg2/resources/arg3/attributes">>},
            {delete_resource_attribute, 4, empty, delete,
                <<"/v2/schema/arg1/arg2/resources/arg3/attributes/arg4">>},
            {get_resource_attribute, 4, empty, get,
                <<"/v2/schema/arg1/arg2/resources/arg3/attributes/arg4">>},
            {list_resource_attributes, 3, empty, get,
                <<"/v2/schema/arg1/arg2/resources/arg3/attributes">>},
            {update_resource_attribute, 4, json, patch,
                <<"/v2/schema/arg1/arg2/resources/arg3/attributes/arg4">>}
        ]},
        {openapi_resource_instances_api, [
            {create_resource_instance, 2, json, post,
                <<"/v2/facts/arg1/arg2/resource_instances">>},
            {delete_resource_instance, 3, empty, delete,
                <<"/v2/facts/arg1/arg2/resource_instances/arg3">>},
            {get_resource_instance, 3, empty, get,
                <<"/v2/facts/arg1/arg2/resource_instances/arg3">>},
            {list_resource_instances, 2, empty, get,
                <<"/v2/facts/arg1/arg2/resource_instances">>},
            {update_resource_instance, 3, json, patch,
                <<"/v2/facts/arg1/arg2/resource_instances/arg3">>}
        ]},
        {openapi_resource_roles_api, [
            {add_parent_resource_role, 5, empty, put,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4/parents/arg5">>},
            {assign_permissions_to_resource_role, 4, json, post,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4/permissions">>},
            {create_resource_role, 3, json, post,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles">>},
            {delete_resource_role, 4, empty, delete,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4">>},
            {get_resource_role, 4, empty, get,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4">>},
            {list_resource_roles, 3, empty, get,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles">>},
            {remove_parent_resource_role, 5, empty, delete,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4/parents/arg5">>},
            {remove_permissions_from_resource_role, 4, json, delete,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4/permissions">>},
            {update_resource_role, 4, json, patch,
                <<"/v2/schema/arg1/arg2/resources/arg3/roles/arg4">>}
        ]},
        {openapi_resources_api, [
            {create_resource, 2, json, post, <<"/v2/schema/arg1/arg2/resources">>},
            {delete_resource, 3, empty, delete, <<"/v2/schema/arg1/arg2/resources/arg3">>},
            {get_resource, 3, empty, get, <<"/v2/schema/arg1/arg2/resources/arg3">>},
            {list_resources, 2, empty, get, <<"/v2/schema/arg1/arg2/resources">>},
            {replace_resource, 3, json, put, <<"/v2/schema/arg1/arg2/resources/arg3">>},
            {update_resource, 3, json, patch, <<"/v2/schema/arg1/arg2/resources/arg3">>}
        ]},
        {openapi_role_assignments_api, [
            {assign_role, 2, json, post, <<"/v2/facts/arg1/arg2/role_assignments">>},
            {list_role_assignments, 2, empty, get, <<"/v2/facts/arg1/arg2/role_assignments">>},
            {unassign_role, 2, json, delete, <<"/v2/facts/arg1/arg2/role_assignments">>}
        ]},
        {openapi_roles_api, [
            {add_parent_role, 4, empty, put,
                <<"/v2/schema/arg1/arg2/roles/arg3/parents/arg4">>},
            {assign_permissions_to_role, 3, json, post,
                <<"/v2/schema/arg1/arg2/roles/arg3/permissions">>},
            {create_role, 2, json, post, <<"/v2/schema/arg1/arg2/roles">>},
            {delete_role, 3, empty, delete, <<"/v2/schema/arg1/arg2/roles/arg3">>},
            {get_role, 3, empty, get, <<"/v2/schema/arg1/arg2/roles/arg3">>},
            {list_roles, 2, empty, get, <<"/v2/schema/arg1/arg2/roles">>},
            {remove_parent_role, 4, empty, delete,
                <<"/v2/schema/arg1/arg2/roles/arg3/parents/arg4">>},
            {remove_permissions_from_role, 3, json, delete,
                <<"/v2/schema/arg1/arg2/roles/arg3/permissions">>},
            {update_role, 3, json, patch, <<"/v2/schema/arg1/arg2/roles/arg3">>}
        ]},
        {openapi_tenants_api, [
            {create_tenant, 2, json, post, <<"/v2/facts/arg1/arg2/tenants">>},
            {delete_tenant, 3, empty, delete, <<"/v2/facts/arg1/arg2/tenants/arg3">>},
            {delete_tenant_user, 4, empty, delete,
                <<"/v2/facts/arg1/arg2/tenants/arg3/users/arg4">>},
            {get_tenant, 3, empty, get, <<"/v2/facts/arg1/arg2/tenants/arg3">>},
            {list_tenant_users, 3, empty, get, <<"/v2/facts/arg1/arg3/tenants/arg2/users">>},
            {list_tenants, 2, empty, get, <<"/v2/facts/arg1/arg2/tenants">>},
            {update_tenant, 3, json, patch, <<"/v2/facts/arg1/arg2/tenants/arg3">>}
        ]},
        {openapi_user_attributes_api, [
            {create_user_attribute, 2, json, post, <<"/v2/schema/arg1/arg2/users/attributes">>},
            {delete_user_attribute, 3, empty, delete,
                <<"/v2/schema/arg1/arg2/users/attributes/arg3">>},
            {get_user_attribute, 3, empty, get,
                <<"/v2/schema/arg1/arg2/users/attributes/arg3">>},
            {list_user_attributes, 2, empty, get, <<"/v2/schema/arg1/arg2/users/attributes">>},
            {update_user_attribute, 3, json, patch,
                <<"/v2/schema/arg1/arg2/users/attributes/arg3">>}
        ]},
        {openapi_users_api, [
            {assign_role_to_user, 3, json, post, <<"/v2/facts/arg1/arg2/users/arg3/roles">>},
            {create_user, 2, json, post, <<"/v2/facts/arg1/arg2/users">>},
            {delete_user, 3, empty, delete, <<"/v2/facts/arg1/arg2/users/arg3">>},
            {get_user, 3, empty, get, <<"/v2/facts/arg1/arg2/users/arg3">>},
            {list_users, 2, empty, get, <<"/v2/facts/arg1/arg2/users">>},
            {replace_user, 3, json, put, <<"/v2/facts/arg1/arg2/users/arg3">>},
            {unassign_role_from_user, 3, json, delete,
                <<"/v2/facts/arg1/arg2/users/arg3/roles">>},
            {update_user, 3, json, patch, <<"/v2/facts/arg1/arg2/users/arg3">>}
        ]},
        {openapi_users_elements_data_api, [
            {elements_assign_role_to_user, 4, json, post,
                <<"/v2/elements/arg1/arg2/config/arg3/data/users/arg4/roles">>},
            {elements_create_user, 3, json, post,
                <<"/v2/elements/arg1/arg2/config/arg3/data/users">>},
            {elements_delete_user, 4, empty, delete,
                <<"/v2/elements/arg1/arg2/config/arg3/data/users/arg4">>},
            {elements_list_roles, 3, empty, get,
                <<"/v2/elements/arg1/arg2/config/arg3/data/roles">>},
            {elements_list_users, 3, empty, get,
                <<"/v2/elements/arg1/arg2/config/arg3/data/users">>},
            {elements_unassign_role_from_user, 4, json, delete,
                <<"/v2/elements/arg1/arg2/config/arg3/data/users/arg4/roles">>},
            {set_config_active, 3, empty, post,
                <<"/v2/elements/arg2/arg3/config/arg1/data/active">>}
        ]}
    ].
