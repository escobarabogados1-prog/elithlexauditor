import { Plus, Pencil, Trash2 } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Dialog,DialogContent,DialogHeader,DialogTitle,DialogDescription } from '@/components/ui/dialog';
import { Label } from '@/components/ui/label';
import type { ReactNode } from 'react';
export function PageHeading({title,subtitle,action,onClick}:{title:string;subtitle:string;action?:string;onClick?:()=>void}){return <div className="mb-8 flex flex-wrap items-end justify-between gap-4"><div><p className="mb-2 text-xs font-medium uppercase text-muted-foreground">Gestión de la explotación</p><h1 className="text-3xl font-semibold">{title}</h1><p className="mt-2 text-sm text-muted-foreground">{subtitle}</p></div>{action&&<Button onClick={onClick}><Plus/>{action}</Button>}</div>;}
export function Empty({title,children}:{title:string;children?:ReactNode}){return <div className="border-y border-dashed py-14 text-center"><p className="text-lg font-medium">{title}</p>{children&&<div className="mt-3 text-sm text-muted-foreground">{children}</div>}</div>;}
export function Field({label,children}:{label:string;children:ReactNode}){return <label className="block space-y-2"><Label asChild><span>{label}</span></Label>{children}</label>;}
export function FormDialog({open,onClose,title,description,children}:{open:boolean;onClose:()=>void;title:string;description:string;children:ReactNode}){return <Dialog open={open} onOpenChange={v=>{if(!v)onClose();}}><DialogContent className="agro-theme max-h-[90dvh] overflow-y-auto sm:max-w-xl"><DialogHeader><DialogTitle>{title}</DialogTitle><DialogDescription>{description}</DialogDescription></DialogHeader>{children}</DialogContent></Dialog>;}
export function EditAction({onClick}:{onClick:()=>void}){return <Button variant="ghost" size="icon" title="Editar" aria-label="Editar" onClick={onClick}><Pencil className="size-4"/></Button>;}
export function DeleteAction({onClick}:{onClick:()=>void}){return <Button variant="ghost" size="icon" title="Eliminar" aria-label="Eliminar" onClick={onClick}><Trash2 className="size-4 text-destructive"/></Button>;}
export const selectClass='h-10 w-full min-w-0 rounded-md border bg-background px-3 text-sm';
