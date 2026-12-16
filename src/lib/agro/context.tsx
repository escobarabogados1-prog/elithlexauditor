import { createContext,useContext } from 'react';
import type { AgroState } from './agro.functions';
import type { AgroMutation } from './model';
export type AgroContextValue={data:AgroState;orgId:string;setOrgId:(id:string)=>void;save:(m:AgroMutation)=>Promise<boolean>;busy:boolean;can:(permission:string,farmId?:string)=>boolean;manage:boolean};
export const AgroContext=createContext<AgroContextValue|null>(null);
export function useAgro(){const value=useContext(AgroContext);if(!value)throw new Error('AGROCAMPI context unavailable');return value;}
