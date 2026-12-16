import { useState,Suspense,type CSSProperties } from 'react';
import { ClientOnly,Link,Outlet,useLocation } from '@tanstack/react-router';
import { useQuery,useQueryClient,useSuspenseQuery } from '@tanstack/react-query';
import { useServerFn } from '@tanstack/react-start';
import { Sprout,LayoutDashboard,Building2,MapPin,Users,ShieldCheck,Palette,LogOut,Menu,X,ChevronRight } from 'lucide-react';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { getAgroState,mutateAgro } from '@/lib/agro/agro.functions';
import { AgroContext } from '@/lib/agro/context';
import type { AgroMutation } from '@/lib/agro/model';
import { AgroAuth } from './auth';
import { selectClass } from './common';
const nav=[{to:'/agro',label:'Vista general',icon:LayoutDashboard},{to:'/agro/empresas',label:'Empresas',icon:Building2},{to:'/agro/fincas',label:'Fincas',icon:MapPin},{to:'/agro/equipo',label:'Equipo',icon:Users},{to:'/agro/permisos',label:'Roles y permisos',icon:ShieldCheck},{to:'/agro/marca',label:'Identidad de marca',icon:Palette}] as const;
export function AgroShell(){return <ClientOnly fallback={<div className="agro-theme min-h-dvh bg-background p-10">Cargando AGROCAMPI SMART…</div>}><Suspense fallback={<div className="agro-theme min-h-dvh bg-background p-10">Cargando su explotación…</div>}><Access/></Suspense></ClientOnly>;}
function Access(){
 const account=useQuery({queryKey:['agro','account'],queryFn:async()=>{const {data,error}=await supabase.auth.getUser();if(error&&error.name!=='AuthSessionMissingError')throw error;return data.user;},retry:false});
 const brand=useQuery({queryKey:['agro','publicBrand'],queryFn:async()=>{const {data,error}=await supabase.from('agro_brand_settings').select('*').single();if(error)throw error;return data;}});
 const color=brand.data?.primary_color;const style=color&&/^#[0-9a-fA-F]{6}$/.test(color)?{'--primary':color,'--sidebar':color} as CSSProperties:undefined;
 if(account.isPending)return <div className="agro-theme min-h-dvh bg-background p-10">Comprobando acceso…</div>;
 return <div className="agro-theme" style={style}>{account.data?<Workspace/>:<AgroAuth name={brand.data?.name??'AGROCAMPI SMART'}/>}</div>;
}
function Workspace(){
 const read=useServerFn(getAgroState);const mutate=useServerFn(mutateAgro);const qc=useQueryClient();const {data}=useSuspenseQuery({queryKey:['agro','workspace'],queryFn:()=>read()});
 const [selected,setSelected]=useState('');const orgId=data.organizations.some(o=>o.id===selected)?selected:data.organizations[0]?.id??'';
 const [busy,setBusy]=useState(false);const [mobile,setMobile]=useState(false);const pathname=useLocation({select:l=>l.pathname});
 const org=data.organizations.find(o=>o.id===orgId);const mine=data.members.find(m=>m.organization_id===orgId&&m.user_id===data.userId);
 const manage=data.superadmin||org?.owner_id===data.userId;
 const can=(permission:string,farmId?:string)=>manage||(!!mine&&(!mine.farm_id||mine.farm_id===farmId)&&data.permissions.some(p=>p.organization_id===orgId&&p.role===mine.role&&p.permission===permission));
 async function save(m:AgroMutation){setBusy(true);try{await mutate({data:m});await qc.invalidateQueries({queryKey:['agro']});toast.success('Cambios guardados');return true;}catch(error){toast.error(error instanceof Error?error.message:'No se pudo guardar');return false;}finally{setBusy(false);}}
 async function signOut(){await qc.cancelQueries();qc.clear();await supabase.auth.signOut();window.history.replaceState(null,'','/agro');await qc.invalidateQueries({queryKey:['agro']});}
 return <AgroContext.Provider value={{data,orgId,setOrgId:setSelected,save,busy,can,manage}}><div className="min-h-dvh bg-background"><aside className={`${mobile?'flex':'hidden'} fixed inset-y-0 left-0 z-40 w-64 flex-col bg-sidebar p-5 text-sidebar-foreground md:flex`}><div className="mb-10 flex items-center gap-3">{data.brand?.logo_url?<img src={data.brand.logo_url} alt={data.brand.name} className="size-10 object-contain"/>:<Sprout className="size-9 shrink-0"/>}<span className="text-base font-semibold leading-snug">{data.brand?.name??'AGROCAMPI SMART'}</span><Button variant="ghost" size="icon" aria-label="Cerrar menú" className="ml-auto md:hidden" onClick={()=>setMobile(false)}><X/></Button></div><p className="mb-4 text-xs text-sidebar-foreground/60">EXPLOTACIONES</p><nav className="space-y-1">{nav.map(item=><Button asChild variant="ghost" className={`w-full justify-start ${pathname===item.to?'bg-sidebar-accent text-sidebar-accent-foreground':'text-sidebar-foreground hover:bg-sidebar-accent hover:text-sidebar-accent-foreground'}`} key={item.to}><Link to={item.to} onClick={()=>setMobile(false)}><item.icon className="mr-1 size-4"/>{item.label}</Link></Button>)}</nav><div className="mt-auto border-t border-sidebar-border pt-5"><p className="mb-4 break-all text-xs text-sidebar-foreground/75">{data.email}</p><Button variant="ghost" className="w-full justify-start text-sidebar-foreground" onClick={signOut}><LogOut/>Cerrar sesión</Button><p className="mt-6 text-xs text-sidebar-foreground/50">ELITH LEX · Colombia</p></div></aside>{mobile&&<div className="fixed inset-0 z-30 bg-foreground/50 md:hidden" onClick={()=>setMobile(false)}/>}
 <div className="md:ml-64"><header className="flex min-h-20 items-center justify-between gap-3 border-b bg-card px-4 md:px-9"><div className="flex min-w-0 items-center gap-3"><Button variant="ghost" size="icon" className="md:hidden" aria-label="Abrir menú" onClick={()=>setMobile(true)}><Menu/></Button><span className="hidden text-sm text-muted-foreground sm:inline">Explotaciones</span><ChevronRight className="hidden size-4 text-muted-foreground sm:block"/><span className="truncate text-sm font-medium">{nav.find(n=>n.to===pathname)?.label??'Vista general'}</span></div><label className="w-44 sm:w-64"><span className="sr-only">Empresa activa</span><select aria-label="Empresa activa" className={selectClass} value={orgId} onChange={e=>setSelected(e.target.value)}>{data.organizations.length===0?<option value="">Sin empresas</option>:data.organizations.map(o=><option value={o.id} key={o.id}>{o.name}</option>)}</select></label></header><main className="mx-auto max-w-7xl px-4 py-8 md:px-9 md:py-10"><Outlet/></main></div></div></AgroContext.Provider>;
}
