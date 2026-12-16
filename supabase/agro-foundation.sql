-- AGROCAMPI: additive schema, independent from the existing audit application.
CREATE TABLE public.agro_platform_roles (
 user_id uuid PRIMARY KEY, role text NOT NULL DEFAULT 'superadmin' CHECK(role='superadmin')
);
GRANT SELECT ON public.agro_platform_roles TO authenticated;
GRANT ALL ON public.agro_platform_roles TO service_role;
ALTER TABLE public.agro_platform_roles ENABLE ROW LEVEL SECURITY;
CREATE POLICY platform_role_self ON public.agro_platform_roles FOR SELECT TO authenticated USING(user_id=(select auth.uid()));
CREATE FUNCTION public.agro_is_superadmin() RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT EXISTS(SELECT 1 FROM public.agro_platform_roles WHERE user_id=(select auth.uid()));
$$;
REVOKE ALL ON FUNCTION public.agro_is_superadmin() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.agro_is_superadmin() TO authenticated,service_role;

CREATE TABLE public.agro_organizations (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL,
 name text NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 150), kind text NOT NULL DEFAULT 'empresa' CHECK(kind IN ('empresa','unidad_productiva')),
 location text NOT NULL DEFAULT '' CHECK(length(location)<=250), general_data text NOT NULL DEFAULT '' CHECK(length(general_data)<=3000),
 created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT,UPDATE,DELETE ON public.agro_organizations TO authenticated;
GRANT ALL ON public.agro_organizations TO service_role;
ALTER TABLE public.agro_organizations ENABLE ROW LEVEL SECURITY;
CREATE INDEX agro_organizations_owner_idx ON public.agro_organizations(owner_id,created_at DESC);

CREATE TABLE public.agro_farms (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), organization_id uuid NOT NULL REFERENCES public.agro_organizations(id) ON DELETE CASCADE,
 name text NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 150), location text NOT NULL DEFAULT '' CHECK(length(location)<=250),
 area_ha numeric(14,4) CHECK(area_ha>0), activity text NOT NULL DEFAULT '' CHECK(length(activity)<=150),
 general_data text NOT NULL DEFAULT '' CHECK(length(general_data)<=3000), created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(organization_id,id)
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.agro_farms TO authenticated;
GRANT ALL ON public.agro_farms TO service_role;
ALTER TABLE public.agro_farms ENABLE ROW LEVEL SECURITY;
CREATE INDEX agro_farms_organization_idx ON public.agro_farms(organization_id,created_at DESC);

CREATE TABLE public.agro_role_permissions (
 organization_id uuid NOT NULL REFERENCES public.agro_organizations(id) ON DELETE CASCADE,
 role text NOT NULL CHECK(role IN ('owner','farm_admin','veterinarian','worker','consultant','animal_owner')),
 permission text NOT NULL CHECK(permission IN ('company.read','company.update','farms.read','farms.create','farms.update','farms.delete','members.manage','permissions.manage')),
 PRIMARY KEY(organization_id,role,permission)
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.agro_role_permissions TO authenticated;
GRANT ALL ON public.agro_role_permissions TO service_role;
ALTER TABLE public.agro_role_permissions ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.agro_memberships (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), organization_id uuid NOT NULL REFERENCES public.agro_organizations(id) ON DELETE CASCADE,
 user_id uuid NOT NULL, role text NOT NULL CHECK(role IN ('owner','farm_admin','veterinarian','worker','consultant','animal_owner')),
 farm_id uuid, display_name text NOT NULL DEFAULT '' CHECK(length(display_name)<=150),
 created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(organization_id,user_id),
 FOREIGN KEY(organization_id,farm_id) REFERENCES public.agro_farms(organization_id,id) ON DELETE CASCADE,
 CHECK(role<>'owner' OR farm_id IS NULL)
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.agro_memberships TO authenticated;
GRANT ALL ON public.agro_memberships TO service_role;
ALTER TABLE public.agro_memberships ENABLE ROW LEVEL SECURITY;
CREATE INDEX agro_memberships_user_idx ON public.agro_memberships(user_id,organization_id);
CREATE INDEX agro_memberships_org_idx ON public.agro_memberships(organization_id);
CREATE INDEX agro_memberships_farm_idx ON public.agro_memberships(organization_id,farm_id);

CREATE TABLE public.agro_invitations (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), organization_id uuid NOT NULL REFERENCES public.agro_organizations(id) ON DELETE CASCADE,
 email text NOT NULL CHECK(email=lower(trim(email)) AND length(email)<=254 AND email ~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$'),
 role text NOT NULL CHECK(role IN ('farm_admin','veterinarian','worker','consultant','animal_owner')),
 farm_id uuid, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(organization_id,email),
 FOREIGN KEY(organization_id,farm_id) REFERENCES public.agro_farms(organization_id,id) ON DELETE CASCADE
);
GRANT SELECT,INSERT,UPDATE,DELETE ON public.agro_invitations TO authenticated;
GRANT ALL ON public.agro_invitations TO service_role;
ALTER TABLE public.agro_invitations ENABLE ROW LEVEL SECURITY;
CREATE INDEX agro_invitations_email_idx ON public.agro_invitations(email,organization_id);
CREATE INDEX agro_invitations_farm_idx ON public.agro_invitations(organization_id,farm_id);

CREATE TABLE public.agro_brand_settings (
 id boolean PRIMARY KEY DEFAULT true CHECK(id), name text NOT NULL DEFAULT 'AGROCAMPI SMART' CHECK(length(trim(name)) BETWEEN 1 AND 100),
 logo_url text NOT NULL DEFAULT '' CHECK(logo_url='' OR (logo_url LIKE 'https://%' AND length(logo_url)<=2000)),
 primary_color text NOT NULL DEFAULT '#174D38' CHECK(primary_color ~ '^#[0-9A-Fa-f]{6}$')
);
GRANT SELECT ON public.agro_brand_settings TO anon;
GRANT SELECT,UPDATE ON public.agro_brand_settings TO authenticated;
GRANT ALL ON public.agro_brand_settings TO service_role;
ALTER TABLE public.agro_brand_settings ENABLE ROW LEVEL SECURITY;
INSERT INTO public.agro_brand_settings(id) VALUES(true);
CREATE POLICY brand_public ON public.agro_brand_settings FOR SELECT TO anon,authenticated USING(true);
CREATE POLICY brand_admin ON public.agro_brand_settings FOR UPDATE TO authenticated USING((select public.agro_is_superadmin())) WITH CHECK((select public.agro_is_superadmin()));

CREATE FUNCTION public.agro_has_permission(_org uuid,_permission text,_farm uuid DEFAULT NULL) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.agro_is_superadmin() OR EXISTS(SELECT 1 FROM public.agro_organizations o WHERE o.id=_org AND o.owner_id=(select auth.uid())) OR EXISTS(
 SELECT 1 FROM public.agro_memberships m JOIN public.agro_role_permissions p ON p.organization_id=m.organization_id AND p.role=m.role
 WHERE m.organization_id=_org AND m.user_id=(select auth.uid()) AND p.permission=_permission AND (m.farm_id IS NULL OR m.farm_id=_farm));
$$;
CREATE FUNCTION public.agro_is_member(_org uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.agro_is_superadmin() OR EXISTS(SELECT 1 FROM public.agro_organizations WHERE id=_org AND owner_id=(select auth.uid())) OR EXISTS(SELECT 1 FROM public.agro_memberships WHERE organization_id=_org AND user_id=(select auth.uid()));
$$;
CREATE FUNCTION public.agro_can_manage_access(_org uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT public.agro_is_superadmin() OR EXISTS(SELECT 1 FROM public.agro_organizations WHERE id=_org AND owner_id=(select auth.uid()));
$$;
REVOKE ALL ON FUNCTION public.agro_has_permission(uuid,text,uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.agro_has_permission(uuid,text,uuid) TO authenticated,service_role;
REVOKE ALL ON FUNCTION public.agro_is_member(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.agro_is_member(uuid) TO authenticated,service_role;
REVOKE ALL ON FUNCTION public.agro_can_manage_access(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.agro_can_manage_access(uuid) TO authenticated,service_role;

CREATE POLICY org_read ON public.agro_organizations FOR SELECT TO authenticated USING(public.agro_is_member(id));
CREATE POLICY org_update ON public.agro_organizations FOR UPDATE TO authenticated USING(public.agro_has_permission(id,'company.update')) WITH CHECK(public.agro_has_permission(id,'company.update'));
CREATE POLICY org_delete ON public.agro_organizations FOR DELETE TO authenticated USING(public.agro_can_manage_access(id));
CREATE POLICY farm_read ON public.agro_farms FOR SELECT TO authenticated USING(public.agro_has_permission(organization_id,'farms.read',id));
CREATE POLICY farm_insert ON public.agro_farms FOR INSERT TO authenticated WITH CHECK(public.agro_has_permission(organization_id,'farms.create'));
CREATE POLICY farm_update ON public.agro_farms FOR UPDATE TO authenticated USING(public.agro_has_permission(organization_id,'farms.update',id)) WITH CHECK(public.agro_has_permission(organization_id,'farms.update',id));
CREATE POLICY farm_delete ON public.agro_farms FOR DELETE TO authenticated USING(public.agro_has_permission(organization_id,'farms.delete',id));
CREATE POLICY membership_read ON public.agro_memberships FOR SELECT TO authenticated USING(user_id=(select auth.uid()) OR public.agro_can_manage_access(organization_id) OR public.agro_has_permission(organization_id,'members.manage'));
CREATE POLICY membership_insert ON public.agro_memberships FOR INSERT TO authenticated WITH CHECK(role<>'owner' AND public.agro_can_manage_access(organization_id));
CREATE POLICY membership_update ON public.agro_memberships FOR UPDATE TO authenticated USING(role<>'owner' AND public.agro_can_manage_access(organization_id)) WITH CHECK(role<>'owner' AND public.agro_can_manage_access(organization_id));
CREATE POLICY membership_delete ON public.agro_memberships FOR DELETE TO authenticated USING(role<>'owner' AND public.agro_can_manage_access(organization_id));
CREATE POLICY permission_read ON public.agro_role_permissions FOR SELECT TO authenticated USING(public.agro_is_member(organization_id));
CREATE POLICY permission_insert ON public.agro_role_permissions FOR INSERT TO authenticated WITH CHECK(role<>'owner' AND public.agro_can_manage_access(organization_id));
CREATE POLICY permission_update ON public.agro_role_permissions FOR UPDATE TO authenticated USING(role<>'owner' AND public.agro_can_manage_access(organization_id)) WITH CHECK(role<>'owner' AND public.agro_can_manage_access(organization_id));
CREATE POLICY permission_delete ON public.agro_role_permissions FOR DELETE TO authenticated USING(role<>'owner' AND public.agro_can_manage_access(organization_id));
CREATE POLICY invitation_read ON public.agro_invitations FOR SELECT TO authenticated USING(email=lower((select auth.jwt()->>'email')) OR public.agro_can_manage_access(organization_id));
CREATE POLICY invitation_insert ON public.agro_invitations FOR INSERT TO authenticated WITH CHECK(public.agro_can_manage_access(organization_id));
CREATE POLICY invitation_update ON public.agro_invitations FOR UPDATE TO authenticated USING(public.agro_can_manage_access(organization_id)) WITH CHECK(public.agro_can_manage_access(organization_id));
CREATE POLICY invitation_delete ON public.agro_invitations FOR DELETE TO authenticated USING(public.agro_can_manage_access(organization_id));

-- Prevent moving rows across tenants or altering immutable ownership/scope.
CREATE FUNCTION public.agro_protect_scope() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
 IF TG_TABLE_NAME='agro_organizations' THEN
  IF NEW.owner_id<>OLD.owner_id OR NEW.id<>OLD.id THEN RAISE EXCEPTION 'Ownership is immutable'; END IF;
 ELSE
  IF NEW.organization_id<>OLD.organization_id THEN RAISE EXCEPTION 'Tenant is immutable'; END IF;
  IF TG_TABLE_NAME='agro_farms' AND NEW.id<>OLD.id THEN RAISE EXCEPTION 'Farm identity is immutable'; END IF;
  IF TG_TABLE_NAME='agro_memberships' AND NEW.user_id<>OLD.user_id THEN RAISE EXCEPTION 'Member identity is immutable'; END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.agro_protect_scope() FROM public,anon,authenticated;
CREATE TRIGGER agro_org_scope BEFORE UPDATE ON public.agro_organizations FOR EACH ROW EXECUTE FUNCTION public.agro_protect_scope();
CREATE TRIGGER agro_farm_scope BEFORE UPDATE ON public.agro_farms FOR EACH ROW EXECUTE FUNCTION public.agro_protect_scope();
CREATE TRIGGER agro_member_scope BEFORE UPDATE ON public.agro_memberships FOR EACH ROW EXECUTE FUNCTION public.agro_protect_scope();
CREATE TRIGGER agro_invitation_scope BEFORE UPDATE ON public.agro_invitations FOR EACH ROW EXECUTE FUNCTION public.agro_protect_scope();
CREATE TRIGGER agro_permission_scope BEFORE UPDATE ON public.agro_role_permissions FOR EACH ROW EXECUTE FUNCTION public.agro_protect_scope();

CREATE FUNCTION public.agro_create_organization(_name text,_kind text DEFAULT 'empresa',_location text DEFAULT '',_general_data text DEFAULT '') RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE org uuid; u uuid:=auth.uid();
BEGIN
 IF u IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 INSERT INTO public.agro_organizations(owner_id,name,kind,location,general_data) VALUES(u,trim(_name),_kind,_location,_general_data) RETURNING id INTO org;
 INSERT INTO public.agro_memberships(organization_id,user_id,role) VALUES(org,u,'owner');
 INSERT INTO public.agro_role_permissions(organization_id,role,permission)
 SELECT org,r,p FROM unnest(ARRAY['owner','farm_admin','veterinarian','worker','consultant','animal_owner']) r CROSS JOIN unnest(ARRAY['company.read','company.update','farms.read','farms.create','farms.update','farms.delete','members.manage','permissions.manage']) p
 WHERE r='owner' OR (r='farm_admin' AND p IN ('company.read','farms.read','farms.update')) OR (r IN ('veterinarian','worker','consultant') AND p IN ('company.read','farms.read')) OR (r='animal_owner' AND p='company.read');
 RETURN org;
END $$;
CREATE FUNCTION public.agro_accept_invitation(_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE inv public.agro_invitations; u uuid:=auth.uid();
BEGIN
 IF u IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 SELECT * INTO inv FROM public.agro_invitations WHERE id=_id AND email=lower(auth.jwt()->>'email') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Invitation unavailable'; END IF;
 INSERT INTO public.agro_memberships(organization_id,user_id,role,farm_id) VALUES(inv.organization_id,u,inv.role,inv.farm_id) ON CONFLICT(organization_id,user_id) DO NOTHING;
 DELETE FROM public.agro_invitations WHERE id=inv.id;
 RETURN inv.organization_id;
END $$;
REVOKE ALL ON FUNCTION public.agro_create_organization(text,text,text,text) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.agro_create_organization(text,text,text,text) TO authenticated,service_role;
REVOKE ALL ON FUNCTION public.agro_accept_invitation(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.agro_accept_invitation(uuid) TO authenticated,service_role;

COMMENT ON TABLE public.agro_organizations IS 'Tenant boundary for species-independent production businesses. Ownership is immutable; creation is atomic via RPC.';
COMMENT ON TABLE public.agro_farms IS 'Species-independent farms; area in hectares. Composite references prevent cross-tenant farm assignment.';
COMMENT ON TABLE public.agro_memberships IS 'One role per account per company; optional farm scope restricts farm data. No roles stored in profiles.';
COMMENT ON TABLE public.agro_platform_roles IS 'Platform superadministrators; only privileged, explicitly authorized provisioning may assign this role. No implicit promotion of audit admins.';
COMMENT ON TABLE public.agro_role_permissions IS 'Configurable company role capabilities. Ownership and access delegation remain owner-only to prevent escalation.';
COMMENT ON TABLE public.agro_invitations IS 'Email-bound invitations accepted by the matching authenticated account; does not send email.';
