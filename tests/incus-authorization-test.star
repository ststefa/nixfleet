
def check(actual, expected, message):
    if actual != expected:
        fail(message)

admin = {"groups": ["other_application", "ics_admin"]}
user = {"groups": ["other_application", "ics_user"]}
guest = {"groups": ["ics_guest"]}
check(authorize_claims(admin, "server:incus", "can_create_certificates"), True, "admin has full access")
check(authorize_claims(user, "project:lab", "can_create_instances"), True, "user can create lab instances")
check(authorize_claims(user, "instance:lab/example", "can_exec"), True, "user can access lab instance")
check(authorize_claims(user, "project:lab", "can_edit"), False, "user cannot edit lab restrictions")
check(authorize_claims(user, "instance:default/example", "can_exec"), False, "user cannot manage other projects")
check(authorize_claims(user, "instance:lab-other/example", "can_exec"), False, "project prefix must match exactly")
check(authorize_claims(guest, "instance:lab/example", "can_view"), True, "guest can view resources")
check(authorize_claims(guest, "instance:lab/example", "can_view_sensitive"), False, "guest cannot view sensitive configuration")
check(authorize_claims(guest, "instance:lab/example", "can_exec"), False, "guest cannot access instances")
check(authorize_claims({"groups": ["other_application"]}, "server:incus", "can_view"), False, "unrelated groups do not grant access")
check(authorize_claims({"groups": "ics_admin"}, "server:incus", "can_view"), False, "invalid group claim is rejected")
check(authorize_claims({}, "server:incus", "can_view"), False, "missing groups are rejected")
