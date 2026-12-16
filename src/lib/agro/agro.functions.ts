import { createServerFn } from '@tanstack/react-start';
import { requireSupabaseAuth } from '@/integrations/supabase/auth-middleware';
import { mutationSchema, type AgroMutation } from './model';

export const getAgroState = createServerFn({method:'GET'}).middleware([requireSupabaseAuth]).handler(async ({context})=>{
 const db=context.supabase;
 const results=await Promise.all([
  db.from('agro_organizations').select('*').order('created_at',{ascending:false}).limit(200),
  db.from('agro_farms').select('*').order('created_at',{ascending:false}).limit(200),
  db.from('agro_memberships').select('*').order('created_at',{ascending:false}).limit(200),
  db.from('agro_role_permissions').select('*').order('organization_id').limit(500),
  db.from('agro_invitations').select('*').order('created_at',{ascending:false}).limit(200),
  db.from('agro_brand_settings').select('*').single(),
  db.rpc('agro_is_superadmin'),
  db.from('agro_organizations').select('id',{count:'exact',head:true}),
  db.from('agro_farms').select('id',{count:'exact',head:true}),
 ]);
 for(const r of results) if(r.error) throw new Error(r.error.message);
 const [orgs,farms,members,perms,invitations,brand,superadmin,orgCount,farmCount]=results;
 return {userId:context.userId,email:typeof context.claims['email']==='string'?context.claims['email']:'',organizations:orgs.data??[],farms:farms.data??[],members:members.data??[],permissions:perms.data??[],invitations:invitations.data??[],brand:brand.data,superadmin:superadmin.data===true,orgCount:orgCount.count??0,farmCount:farmCount.count??0};
});
export type AgroState = Awaited<ReturnType<typeof getAgroState>>;

export const mutateAgro = createServerFn({method:'POST'}).middleware([requireSupabaseAuth]).inputValidator((input:AgroMutation)=>mutationSchema.parse(input)).handler(async({data,context})=>{
 const db=context.supabase;
 // All ordinary operations use the caller's authenticated client; PostgreSQL RLS is authoritative.
 const run=async()=>{
  switch(data.action){
   case 'createOrg': return db.rpc('agro_create_organization',{_name:data.value.name,_kind:data.value.kind,_location:data.value.location,_general_data:data.value.general_data});
   case 'updateOrg': return db.from('agro_organizations').update(data.value).eq('id',data.id).select('id').single();
   case 'deleteOrg': return db.from('agro_organizations').delete().eq('id',data.id).select('id').single();
   case 'createFarm': return db.from('agro_farms').insert(data.value).select('id').single();
   case 'updateFarm': return db.from('agro_farms').update(data.value).eq('id',data.id).select('id').single();
   case 'deleteFarm': return db.from('agro_farms').delete().eq('id',data.id).select('id').single();
   case 'invite': return db.from('agro_invitations').insert(data.value).select('id').single();
   case 'acceptInvite': return db.rpc('agro_accept_invitation',{_id:data.id});
   case 'deleteInvite': return db.from('agro_invitations').delete().eq('id',data.id).select('id').single();
   case 'updateMember': return db.from('agro_memberships').update({role:data.role,farm_id:data.farm_id,display_name:data.display_name}).eq('id',data.id).select('id').single();
   case 'deleteMember': return db.from('agro_memberships').delete().eq('id',data.id).select('id').single();
   case 'permission': {
    const row={organization_id:data.organization_id,role:data.role,permission:data.permission};
    if(data.enabled) return db.from('agro_role_permissions').upsert(row,{onConflict:'organization_id,role,permission'}).select('permission').single();
    return db.from('agro_role_permissions').delete().eq('organization_id',data.organization_id).eq('role',data.role).eq('permission',data.permission).select('permission').single();
   }
   case 'brand': return db.from('agro_brand_settings').update(data.value).eq('id',true).select('id').single();
  }
 };
 const result=await run();
 if(result.error) throw new Error(result.error.message);
 return {ok:true};
});
