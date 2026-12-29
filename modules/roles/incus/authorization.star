
# Only ordinary resource metadata is visible to users and guests. Sensitive
# configuration and global administration remain outside the viewer grants.
VIEWABLE_TYPES = [
    "server", "project", "instance", "image", "image_alias", "profile",
    "network", "network_acl", "storage_pool", "storage_volume",
]

LAB_PROJECT_PERMISSIONS = [
    "can_create_instances", "can_create_images", "can_create_image_aliases",
    "can_create_profiles", "can_create_storage_volumes", "can_view_events",
    "can_view_operations",
]

LAB_OBJECT_TYPES = ["instance", "image", "image_alias", "profile", "storage_volume"]
LAB_OBJECT_PERMISSIONS = [
    "can_edit", "can_view_sensitive", "can_access_console", "can_connect_tcp",
    "can_exec", "can_update_state", "can_access_files", "can_connect_nbd",
    "can_connect_sftp", "can_manage_snapshots", "can_manage_backups",
]

def authorize_claims(claims, object, entitlement):
    if type(claims) != "dict":
        return False
    groups = claims.get("groups", [])
    if type(groups) != "list":
        return False
    if ADMIN_GROUP in groups:
        return True
    is_user = USER_GROUP in groups
    if not is_user and GUEST_GROUP not in groups:
        return False
    object_type = object.split(":", 1)[0]
    if entitlement == "can_view" and object_type in VIEWABLE_TYPES:
        return True
    if object == "server:incus" and entitlement == "can_view_resources":
        return True
    if not is_user:
        return False
    if object == "project:lab":
        return entitlement in LAB_PROJECT_PERMISSIONS
    if object_type in LAB_OBJECT_TYPES and object.startswith(object_type + ":lab/"):
        return entitlement in LAB_OBJECT_PERMISSIONS
    return False

def authorize(details, object, entitlement):
    return authorize_claims(details.Claims, object, entitlement)
