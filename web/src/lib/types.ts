import type { Timestamp } from 'firebase/firestore';

export type Role = 'admin' | 'dealer' | 'operator';

export interface UserProfile {
  id: string;
  name: string;
  email: string;
  phone?: string;
  role: Role;
  dealerUid?: string | null;
  createdAt?: Timestamp;
}

export interface FieldSetup {
  length: number;
  width: number;
  implementWidth: number;
  headland: number;
  overlapPercent: number;
  minTurnRadius: number;
}

export interface FieldDoc extends FieldSetup {
  id: string;
  name: string;
  ownerUid: string;
  dealerUid?: string | null;
  createdAt?: Timestamp;
  updatedAt?: Timestamp;
}

export type LicenceStatus = 'unused' | 'active' | 'revoked';

export interface Licence {
  id: string; // the key
  serial: string;
  model: string;
  status: LicenceStatus;
  dealerUid?: string | null;
  customerName?: string;
  deviceId?: string | null;
  activatedBy?: string | null;
  activatedAt?: Timestamp | null;
  createdAt?: Timestamp;
}

export type SimState = 'idle' | 'ready' | 'running' | 'paused' | 'completed';

export interface Device {
  id: string;
  name: string;
  licenceKey: string;
  ownerUid: string;
  dealerUid?: string | null;
  appVersion?: string;
  dataMode?: 'simulation';
  lastSeen?: Timestamp;
  state?: SimState;
  progress?: number;
  pass?: number;
  passCount?: number;
  speedKmh?: number;
  x?: number;
  y?: number;
  heading?: number;
  working?: boolean;
  fieldName?: string;
  field?: FieldSetup;
  jobId?: string | null;
}

export interface Job {
  id: string;
  ownerUid: string;
  dealerUid?: string | null;
  deviceId: string;
  dataMode?: 'simulation';
  fieldName: string;
  field: FieldSetup;
  passCount: number;
  totalDistance: number;
  state: SimState;
  progress: number;
  distance: number;
  workedAreaM2: number;
  speedKmh: number;
  startedAt?: Timestamp;
  updatedAt?: Timestamp;
  endedAt?: Timestamp | null;
  report?: string;
}

export interface Enquiry {
  id: string;
  name: string;
  phone: string;
  email?: string;
  village?: string;
  message?: string;
  type: 'demo' | 'dealer' | 'support';
  status: 'new' | 'contacted' | 'closed';
  createdAt?: Timestamp;
}
