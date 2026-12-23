export interface WorkerProfile {
  id: string;
  name: string;
  colorId: string;
  notes?: string | null;
}

export interface CustomServiceItem {
  name: string;
  durationMinutes: number;
}

export interface NonWorkingPeriod {
  id: string;
  label: string;
  startDate: string; // YYYY-MM-DD
  endDate: string; // YYYY-MM-DD
}

export interface ScheduleBreak {
  id: string;
  label: string;
  startMinutes: number;
  endMinutes: number;
  workerId?: string | null;
  weekdays?: number[];
  specificDate?: string | null;
}

export interface ScheduleConfig {
  defaultSlotDurationMinutes: number;
  slotMinutesFromMidnight: number[];
  breaks: ScheduleBreak[];
}

export interface AppPreferencesDoc {
  clientLabelPlural: string;
  clientLabelSingular: string;
  services: CustomServiceItem[];
  schedule: ScheduleConfig;
  nonWorkingPeriods: NonWorkingPeriod[];
  multiWorkerEnabled: boolean;
  workers: WorkerProfile[];
  updatedAt: Date;
}

export interface AppointmentDoc {
  syncId: string;
  googleCalendarEventId?: string | null;
  workerId?: string | null;
  clientSyncId?: string | null;
  clientName: string;
  clientRawPhone: string;
  clientPhoneE164: string;
  clientGoogleContactId?: string | null;
  title: string;
  notes?: string | null;
  startTime: Date;
  endTime: Date;
  reminderSent: boolean;
  deleted: boolean;
  createdAt?: Date | null;
  lastModified: Date;
}

export interface ClientDoc {
  syncId: string;
  googleContactId?: string | null;
  name: string;
  rawPhone: string;
  phoneE164: string;
  generalNotes?: string | null;
  deleted: boolean;
  lastModified: Date;
}

export interface TemplateDoc {
  id: string;
  name: string;
  body: string;
  isDefault: boolean;
  deleted: boolean;
  sortOrder: number;
  updatedAt: Date;
}

export type WebThemeMode = 'system' | 'light' | 'dark';
export type WebViewTab = 'agenda' | 'archive' | 'clients' | 'templates' | 'settings';
