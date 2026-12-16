import { createFileRoute } from '@tanstack/react-router';
import { AgroShell } from '@/components/agro/shell';
import { agroHead } from '@/lib/agro/model';
export const Route=createFileRoute('/agro')({head:()=>agroHead('Gestión agropecuaria','Acceso seguro a empresas, unidades productivas, fincas y equipos de trabajo.'),component:AgroShell});
