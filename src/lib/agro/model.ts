import { z } from 'zod';
export const roles = ['owner','farm_admin','veterinarian','worker','consultant','animal_owner'] as const;
export const roleLabels: Record<(typeof roles)[number], string> = {owner:'Propietario de empresa',farm_admin:'Administrador de finca',veterinarian:'Veterinario',worker:'Trabajador',consultant:'Consultor',animal_owner:'Propietario de animales en finca de terceros'};
export const permissions = ['company.read','company.update','farms.read','farms.create','farms.update','farms.delete','members.manage','permissions.manage'] as const;
export const permissionLabels: Record<(typeof permissions)[number], string> = {'company.read':'Consultar empresa','company.update':'Editar empresa','farms.read':'Consultar fincas','farms.create':'Crear fincas','farms.update':'Editar fincas','farms.delete':'Eliminar fincas','members.manage':'Consultar equipo','permissions.manage':'Administrar permisos (reservado al propietario)'};
export const orgSchema = z.object({name:z.string().trim().min(1,'Escriba un nombre').max(150),kind:z.enum(['empresa','unidad_productiva']),location:z.string().trim().max(250),general_data:z.string().trim().max(3000)});
export const farmSchema = z.object({organization_id:z.string().uuid(),name:z.string().trim().min(1,'Escriba un nombre').max(150),location:z.string().trim().max(250),area_ha:z.number().positive('La extensión debe ser mayor que cero').max(9999999999).nullable(),activity:z.string().trim().max(150),general_data:z.string().trim().max(3000)});
export const brandSchema = z.object({name:z.string().trim().min(1).max(100),logo_url:z.union([z.literal(''),z.string().url().max(2000).refine(v=>v.startsWith('https://'),'Use una dirección HTTPS')]),primary_color:z.string().regex(/^#[0-9a-fA-F]{6}$/)});
export const mutationSchema = z.discriminatedUnion('action',[
 z.object({action:z.literal('createOrg'),value:orgSchema}),
 z.object({action:z.literal('updateOrg'),id:z.string().uuid(),value:orgSchema}),
 z.object({action:z.literal('deleteOrg'),id:z.string().uuid()}),
 z.object({action:z.literal('createFarm'),value:farmSchema}),
 z.object({action:z.literal('updateFarm'),id:z.string().uuid(),value:farmSchema}),
 z.object({action:z.literal('deleteFarm'),id:z.string().uuid()}),
 z.object({action:z.literal('invite'),value:z.object({organization_id:z.string().uuid(),email:z.string().trim().email().max(254).transform(v=>v.toLowerCase()),role:z.enum(['farm_admin','veterinarian','worker','consultant','animal_owner']),farm_id:z.string().uuid().nullable()})}),
 z.object({action:z.literal('acceptInvite'),id:z.string().uuid()}),
 z.object({action:z.literal('deleteInvite'),id:z.string().uuid()}),
 z.object({action:z.literal('updateMember'),id:z.string().uuid(),role:z.enum(['farm_admin','veterinarian','worker','consultant','animal_owner']),farm_id:z.string().uuid().nullable(),display_name:z.string().trim().max(150)}),
 z.object({action:z.literal('deleteMember'),id:z.string().uuid()}),
 z.object({action:z.literal('permission'),organization_id:z.string().uuid(),role:z.enum(['farm_admin','veterinarian','worker','consultant','animal_owner']),permission:z.enum(permissions),enabled:z.boolean()}),
 z.object({action:z.literal('brand'),value:brandSchema}),
]);
export type AgroMutation = z.infer<typeof mutationSchema>;
export const agroHead = (title:string,description:string) => ({meta:[{title:`${title} | AGROCAMPI SMART`},{name:'description',content:description},{property:'og:title',content:`${title} | AGROCAMPI SMART`},{property:'og:description',content:description},{property:'og:type',content:'website'},{name:'twitter:card',content:'summary'}]});
